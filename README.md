# Headphone AI

App iOS cá nhân để hỏi Gemini bằng mic tai nghe, nhận tiếng báo khi có kết quả và chủ động chạm để nghe trả lời.

Hỗ trợ tai nghe Bluetooth, có dây hoặc USB tương thích của mọi hãng. Khả năng nhận lệnh phụ thuộc thiết bị và iOS, không có cam kết hỗ trợ mọi cảm biến chạm.

## Sử dụng

1. Kết nối tai nghe có mic với iPhone chạy iOS 17 trở lên.
2. Mở Cài đặt trong app, nhập API key và lưu vào Keychain. Mặc định dùng `gemini-helium`, suy luận High.
3. Bật chế độ kiểm tra tín hiệu để chọn giữa tăng âm lượng hai lần và lệnh phát/tạm dừng. Chế độ này không gửi Gemini.
4. Dừng kiểm tra, tắt chế độ kiểm tra rồi bật phiên thật.
5. Kích hoạt để thu câu hỏi. Chạm tiếp hoặc ngừng nói để gửi.
6. App báo khi có kết quả và chờ thao tác tiếp theo mới đọc. Khi đang đọc, thao tác để tạm dừng hoặc đọc tiếp.

Không gửi lịch sử hội thoại. Không có thao tác bỏ qua câu trả lời qua tai nghe. Có nút điều khiển trực tiếp để kiểm tra khi tai nghe không gửi lệnh.

## Build và cài IPA

Mỗi push chạy GitHub Actions trên macOS, kiểm thử Swift và simulator, rồi build IPA **chưa ký**. Tải tại mục Artifacts của lượt chạy thành công. IPA chưa ký cần công cụ và chứng chỉ ký phù hợp trước khi cài lên iPhone.

Workflow cũng có tùy chọn ký trực tiếp bằng GitHub Secrets. Xem [hướng dẫn cài và cấu hình ký](docs/INSTALL.md).

## Giới hạn cần biết

- Tăng âm lượng hai lần là nhận biết thay đổi giá trị âm lượng. Không phân biệt được nguồn và có thể không hoạt động ở mức tối đa. App không tự chỉnh lại âm lượng.
- Lệnh media do iOS điều phối, app ở phía trước cũng chưa bảo đảm nhận được. Chuyển bài chỉ ghi nhật ký trong bản đầu.
- Mic phải là mic tai nghe được iOS nhận diện. Không tự thu bằng mic iPhone hoặc đọc ra loa iPhone khi tai nghe mất kết nối.
- Màn hình được giữ sáng khi bật phiên. Vào nền, mất tai nghe hoặc cuộc gọi gián đoạn sẽ dừng phiên.
- Nhận dạng tiếng Việt dùng Speech của Apple, có thể cần mạng. Văn bản câu hỏi được gửi Google Gemini và có thể phát sinh phí API.
- API dùng `store=false`. Điều này không thay thế chính sách dữ liệu của Apple hoặc Google.
- Chưa đo pin và chưa kiểm chứng lệnh tai nghe trên thiết bị thật bằng CI.

## Phát triển

Trên Mac có Xcode và XcodeGen, chạy `swift test`, `xcodegen generate`, rồi mở `HeadphoneAI.xcodeproj`. Trên Windows có thể sửa mã và dùng GitHub Actions để biên dịch iOS. Không cần thư viện iOS bên thứ ba.

Kiểm thử Python cho metadata chứng chỉ chạy bằng `python -m unittest discover -s PythonTests -v`.

## Tài liệu API và ký

- [Gemini Helium và thinking levels](https://aistudio.google.com/docs/whats-new-gemini-helium)
- [Interactions API và store=false](https://aistudio.google.com/docs/interactions-overview)
- [Interactions HTTP reference](https://aistudio.google.com/api-reference/interactions-api/create-interaction)
- [GitHub hướng dẫn ký Xcode app](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications)
