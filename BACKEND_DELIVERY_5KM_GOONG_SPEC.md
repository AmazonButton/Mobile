# Backend handoff: giao hàng miễn phí trong phạm vi 5 km bằng Goong

## Mục tiêu

Backend là nguồn quyết định duy nhất cho điều kiện giao hàng:

- Quãng đường theo tuyến giao thông từ cửa hàng đến địa chỉ khách hàng **không vượt quá 5.000 mét**: cho phép tạo đơn và `shippingFee = 0`.
- Quãng đường lớn hơn 5.000 mét: từ chối tạo đơn.
- Thiếu tọa độ, Goong không trả được tuyến đường hoặc dịch vụ kiểm tra không sẵn sàng: tạm thời từ chối tạo đơn (fail closed).
- Cùng một quy tắc áp dụng cho đặt hàng trên mobile và sự kiện từ nút vật lý.

Khoảng cách ở đây là quãng đường Goong đề xuất cho `vehicle=motorcycle`, không phải khoảng cách đường chim bay và không phải theo dõi GPS trực tiếp.

## Hiện trạng đã đối chiếu

Đối chiếu backend `main` tại commit `db3f718ff0bad42bf819a67d5ed43349253e6456` ngày 16/11/2026:

- `POST /orders/quick-reorder` đã tồn tại nhưng chỉ nhận `deviceId`.
- Backend đã lưu `shippingFee` và luồng nút hiện mặc định phí bằng `0`.
- `CustomerAddress` đã có `latitude` và `longitude`.
- Chưa có `POST /orders/delivery-quote`.
- Chưa có kiểm tra giới hạn 5 km khi tạo đơn.
- Chưa có dữ liệu tọa độ giao hàng rõ ràng trên `Store`.

Đây là đối chiếu source code, không chứng minh môi trường production đã deploy cùng revision.

## API key và cấu hình

Backend cần một Goong REST API key trong secret của môi trường chạy:

```env
GOONG_API_KEY=<goong-rest-api-key>
```

Khuyến nghị tạo key riêng cho backend để tách quota, theo dõi và thu hồi độc lập với key đóng gói trong mobile. Cấu hình key trong Render/secret manager của môi trường; file `.env` thật phải được gitignore. Tài liệu, log, response API và exception không được chứa giá trị key.

Không cần đưa API key thật vào tài liệu này hoặc gửi qua chat. Người quản trị backend tự thêm key vào secret của từng môi trường.

Chính sách 5 km là quy tắc nghiệp vụ cố định:

```ts
export const MAX_FREE_DELIVERY_DISTANCE_METERS = 5_000;
```

Không nhận giới hạn khoảng cách từ mobile.

Tài liệu Goong: <https://help.goong.io/kb/rest-api-v2/distance-matrix-rest-api-v2/distance-matrix-v2/>

## Dữ liệu cần có

### Store

Bổ sung tọa độ điểm xuất phát giao hàng:

```prisma
latitude  Decimal? @map("latitude") @db.Decimal(10, 7)
longitude Decimal? @map("longitude") @db.Decimal(10, 7)
```

Migration phải giữ nullable để triển khai an toàn. Cửa hàng chưa có tọa độ không được nhận đơn mới qua quy tắc này và trả `STORE_COORDINATES_MISSING`.

### CustomerAddress

Tái sử dụng `latitude` và `longitude` hiện có. Backend đọc tọa độ theo `addressId` từ database sau khi kiểm tra địa chỉ thuộc khách hàng đang đăng nhập.

Địa chỉ nhập thủ công hoặc geocode thất bại có tọa độ null phải trả `ADDRESS_COORDINATES_MISSING`.

### Order snapshot

Khi tạo đơn thành công, lưu snapshot phục vụ đối soát:

```text
delivery_address_id
shipping_latitude
shipping_longitude
delivery_distance_meters
delivery_distance_source = GOONG_DISTANCE_MATRIX_V2
shipping_fee = 0
```

Nếu chưa muốn migration `delivery_distance_*` ngay trong MVP, tối thiểu phải lưu địa chỉ/tọa độ snapshot và `shippingFee = 0`. Khoảng cách vẫn nên được bổ sung để điều tra tranh chấp sau này.

## Goong client phía backend

Gọi REST API V2:

```http
GET https://rsapi.goong.io/v2/distancematrix
    ?origins=<storeLat>,<storeLng>
    &destinations=<addressLat>,<addressLng>
    &vehicle=motorcycle
    &api_key=<server-secret>
```

Đọc phần tử đầu tiên:

```json
{
  "rows": [
    {
      "elements": [
        {
          "status": "OK",
          "distance": { "text": "4.82 km", "value": 4820 },
          "duration": { "text": "14 phút", "value": 840 }
        }
      ]
    }
  ]
}
```

Chỉ dùng `distance.value`; không parse `distance.text`. Giá trị hợp lệ phải là số nguyên không âm. Timeout đề xuất 5-8 giây. Ánh xạ timeout, HTTP lỗi, JSON lỗi, `ZERO_RESULTS` hoặc status khác `OK` sang lỗi dịch vụ ổn định của hệ thống.

Có thể cache theo `storeId + addressId + phiên bản tọa độ + vehicle` trong 10-30 phút để giảm chi phí. Bất kỳ thay đổi tọa độ nào phải làm mất hiệu lực cache.

## Endpoint 1: kiểm tra trước khi đặt

```http
POST /api/v1/orders/delivery-quote
Authorization: Bearer <customer-token>
Content-Type: application/json
```

Request:

```json
{
  "deviceId": "SOB-000003",
  "addressId": "42"
}
```

Backend thực hiện theo thứ tự:

1. Xác thực role `CUSTOMER` và customer profile.
2. Kiểm tra nút thuộc khách hàng.
3. Lấy cửa hàng được gán cho nút.
4. Kiểm tra địa chỉ thuộc khách hàng.
5. Đọc tọa độ cửa hàng và địa chỉ từ database.
6. Gọi Goong Distance Matrix.
7. So sánh `distance.value <= 5000`.

Response hợp lệ:

```json
{
  "success": true,
  "message": "Địa chỉ nằm trong phạm vi giao hàng miễn phí",
  "data": {
    "eligible": true,
    "distanceMeters": 4820,
    "maxDistanceMeters": 5000,
    "shippingFee": 0,
    "reasonCode": null
  }
}
```

Response ngoài phạm vi vẫn có thể dùng HTTP 200 cho quote, vì đây là kết quả nghiệp vụ chứ không phải request sai:

```json
{
  "success": true,
  "message": "Địa chỉ nằm ngoài phạm vi giao hàng 5 km",
  "data": {
    "eligible": false,
    "distanceMeters": 6310,
    "maxDistanceMeters": 5000,
    "shippingFee": 0,
    "reasonCode": "ADDRESS_OUTSIDE_DELIVERY_AREA"
  }
}
```

## Endpoint 2: mở rộng quick reorder

```http
POST /api/v1/orders/quick-reorder
```

Request mobile mới:

```json
{
  "deviceId": "SOB-000003",
  "addressId": "42"
}
```

`addressId` bắt buộc đối với request từ mobile. Backend phải chạy lại toàn bộ kiểm tra quyền sở hữu và khoảng cách trong luồng tạo đơn; không tin quote, `distanceMeters`, tọa độ hoặc `shippingFee` do client gửi.

Điều kiện tạo đơn:

```text
eligible == true
distanceMeters <= 5000
shippingFee == 0
```

Việc kiểm tra và tạo đơn phải nằm trong luồng nhất quán hiện có. Nếu có thay đổi địa chỉ/cửa hàng giữa quote và create, kết quả lúc create là kết quả cuối cùng.

## Sự kiện từ nút vật lý

Nút vật lý không có `addressId` từ mobile. Backend phải:

1. Lấy địa chỉ mặc định hiện tại của khách hàng sở hữu nút.
2. Chạy cùng delivery eligibility service.
3. Chỉ tạo đơn khi khoảng cách không vượt quá 5 km.
4. Khi bị từ chối, không giữ reservation/order/idempotency residue.
5. Gửi notification cho khách hàng với lý do và hướng dẫn đổi địa chỉ mặc định.

Không tạo một bản logic khoảng cách riêng cho IoT; cả mobile và IoT phải gọi cùng service nội bộ.

## Mã lỗi

| HTTP | `errorCode` | Khi dùng |
| --- | --- | --- |
| 400 | `DELIVERY_ADDRESS_REQUIRED` | Mobile không gửi `addressId` |
| 400 | `ADDRESS_COORDINATES_MISSING` | Địa chỉ chưa có tọa độ |
| 400 | `STORE_COORDINATES_MISSING` | Cửa hàng chưa có tọa độ |
| 403 | `DELIVERY_ADDRESS_ACCESS_DENIED` | Địa chỉ không thuộc khách hàng |
| 409 | `ADDRESS_OUTSIDE_DELIVERY_AREA` | Tạo đơn với khoảng cách lớn hơn 5 km |
| 422 | `DELIVERY_ROUTE_NOT_FOUND` | Goong không tìm được tuyến đường |
| 503 | `DELIVERY_DISTANCE_UNAVAILABLE` | Goong timeout/lỗi tạm thời |

Response lỗi thống nhất:

```json
{
  "success": false,
  "errorCode": "ADDRESS_OUTSIDE_DELIVERY_AREA",
  "message": "Địa chỉ giao hàng nằm ngoài phạm vi 5 km của cửa hàng.",
  "data": {
    "distanceMeters": 6310,
    "maxDistanceMeters": 5000
  }
}
```

Không trả API key, URL chứa key, stack trace hoặc raw payload của nhà cung cấp.

## Bảo mật và tính đúng đắn

- Chỉ nhận `deviceId` và `addressId` từ mobile; backend tự đọc store, customer và tọa độ.
- Không nhận hoặc tin `shippingFee`, `distanceMeters`, `storeLatitude`, `storeLongitude`, `addressLatitude`, `addressLongitude` từ client.
- Kiểm tra ownership trước khi trả thông tin khoảng cách để tránh BOLA/IDOR.
- Giữ idempotency hiện có của quick reorder.
- Rate-limit endpoint quote theo user/device/address.
- Không log query URL hoàn chỉnh vì có API key.
- Chuẩn hóa log bằng request ID, store ID, address ID, latency, provider status và distance; không log secret.

## Test bắt buộc

### Unit

- Parse Goong response `OK` và lấy `distance.value`.
- Chính xác 5.000 m được phép; 5.001 m bị từ chối.
- Reject giá trị âm, thiếu distance, JSON sai và status không `OK`.
- Timeout/provider error ánh xạ đúng error code.
- Client gửi `shippingFee` hoặc tọa độ không làm thay đổi kết quả server.

### Service/integration

- Địa chỉ trong phạm vi tạo đơn với `shippingFee = 0`.
- Địa chỉ ngoài phạm vi không tạo order, order item, stock reservation hoặc idempotency residue.
- Địa chỉ của khách hàng khác bị từ chối trước khi gọi Goong.
- Nút của khách hàng khác bị từ chối trước khi gọi Goong.
- Thiếu tọa độ cửa hàng/địa chỉ fail closed.
- Quick reorder kiểm tra lại dù quote trước đó hợp lệ.
- Nút vật lý dùng địa chỉ mặc định và áp dụng cùng giới hạn.
- Hai request đồng thời không tạo đơn trùng.

### Contract

- Envelope và mã lỗi đúng như tài liệu.
- `distanceMeters` là số nguyên theo mét.
- `shippingFee` luôn bằng `0` cho đơn đủ điều kiện.
- OpenAPI/Swagger mô tả đủ request, response và error codes.

## Definition of done

- Migration được áp dụng trên môi trường kiểm thử và production theo quy trình backend.
- Mọi cửa hàng nhận đơn đã có tọa độ hợp lệ.
- `GOONG_API_KEY` được cấu hình dưới dạng secret và không xuất hiện trong Git history/log.
- `delivery-quote`, mobile quick reorder và IoT event dùng chung delivery eligibility service.
- Test biên 5.000/5.001 m và các nhánh fail closed đều đạt.
- Mobile có thể phân biệt ngoài phạm vi, thiếu tọa độ và dịch vụ tạm lỗi bằng `errorCode`.
- Production smoke test dùng tài khoản/địa chỉ kiểm thử, không tạo giao dịch thật ngoài phạm vi được phép.

## Hợp đồng mobile chờ backend

Sau khi backend hoàn tất, mobile sẽ:

1. Gửi `deviceId + addressId` tới `delivery-quote` khi mở hoặc đổi địa chỉ trong sheet xác nhận.
2. Hiển thị khoảng cách và nhãn “Miễn phí giao hàng”.
3. Khóa nút đặt khi `eligible == false` hoặc quote chưa hoàn tất.
4. Gửi `deviceId + addressId` tới `quick-reorder`.
5. Hiển thị thông báo phù hợp theo `errorCode`; mobile không tự ghi đè quyết định backend.
