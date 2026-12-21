# Tải, ký và thử Headphone AI

## Lấy IPA chưa ký

Mở tab Actions của repository, chọn lượt chạy iOS build thành công và tải artifact tên `HeadphoneAI-unsigned-...`. Giải nén artifact để lấy `HeadphoneAI-unsigned.ipa`.

IPA này chưa cài chạy được ngay. Dùng công cụ ký IPA bạn đã có và chứng chỉ P12 cùng provisioning profile phù hợp. Nếu công cụ ký thay bundle ID, bảo đảm identifier mới được profile cho phép. Không tải chứng chỉ lên dịch vụ không tin cậy.

## Ký ngay trong GitHub Actions

Tại Settings → Secrets and variables → Actions, tạo các repository secrets.

| Secret | Nội dung |
|---|---|
| `BUILD_CERTIFICATE_BASE64` | Toàn bộ file P12 được mã hóa Base64 |
| `P12_PASSWORD` | Mật khẩu P12, có thể bỏ trống nếu file không có mật khẩu |
| `BUILD_PROVISION_PROFILE_BASE64` | Toàn bộ file mobileprovision được mã hóa Base64 |

Nếu profile dùng wildcard, thêm repository variable `BUNDLE_ID` bằng identifier cụ thể được profile cho phép, ví dụ `vn.personal.headphoneai`. Với profile cụ thể, workflow tự suy ra identifier. Không cần nhập Team ID hoặc tên chứng chỉ thủ công.

Có thể chuyển file sang Base64 trên Windows bằng PowerShell rồi dán từ clipboard trực tiếp vào ô GitHub Secret. Thay đường dẫn bằng file bạn sở hữu.

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes('C:\Signing\certificate.p12')) | Set-Clipboard
[Convert]::ToBase64String([IO.File]::ReadAllBytes('C:\Signing\profile.mobileprovision')) | Set-Clipboard
```

Thực hiện từng lệnh và lưu secret tương ứng trước khi chạy lệnh tiếp. Không dán kết quả vào chat, issue, commit hoặc log. Xóa clipboard sau khi cấu hình.

Trong tab Actions, chọn iOS build → Run workflow, nhánh `main`, bật `Sign IPA using repository secrets`. Workflow chạy kiểm thử trước khi ký. Tải artifact `HeadphoneAI-signed-...` khi job ký thành công.

Phương thức export được suy ra từ profile. Profile Development và Ad Hoc phải chứa UDID thiết bị của bạn. Profile App Store tạo bản dành cho phân phối qua App Store Connect, không bảo đảm cài trực tiếp bằng file. Enterprise cần quyền sử dụng hợp lệ và cấu hình tin cậy theo tổ chức cấp chứng chỉ. File P12 riêng lẻ chưa đủ để bảo đảm cài đặt thành công.

Chứng chỉ hết hạn hoặc bị thu hồi có thể khiến app không cài hoặc không mở được. Workflow kiểm tra hạn profile nhưng không thể bảo đảm trạng thái thu hồi chứng chỉ trong mọi tình huống.

## Cấu hình app

1. Kết nối tai nghe và kiểm tra đầu vào âm thanh trên iPhone.
2. Mở Headphone AI, cấp quyền microphone và Speech khi được hỏi.
3. Nhập Gemini API key của bạn trong Cài đặt. Không nhập key vào workflow GitHub.
4. Chạy chế độ Chỉ kiểm tra tín hiệu tai nghe. Thử tăng âm lượng từng lần, hai lần liên tiếp và phát/tạm dừng, rồi xem nhật ký.
5. Chọn cách kích hoạt nhận được ổn định, dừng phiên thử và bật phiên thật.
6. Dùng nút trên màn hình để kiểm chứng luồng AI độc lập với tai nghe trước, rồi thử điều khiển từ xa.

App không tự chuyển model khi Gemini trả lỗi. Nếu tài khoản không truy cập được `gemini-helium`, kiểm tra quyền và model ID theo tài liệu Google rồi sửa trong cài đặt.

## Checklist thử thiết bị thật

- Kiểm tra tên mic hiển thị và thử nói nhỏ khi đặt iPhone xa để xác nhận mic tai nghe.
- Thử tăng âm lượng hai lần ở mức giữa và mức tối đa. Không tăng tới mức nghe khó chịu.
- Xác nhận không đọc ngay khi có kết quả, chỉ có âm báo.
- Thử đọc, tạm dừng, tiếp tục, sau đó hỏi câu mới khi đọc xong.
- Ngắt tai nghe trong lúc thu và đọc, xác nhận app dừng phiên.
- Thử mất mạng, API key sai, hết hạn mức, câu hỏi rỗng và thao tác liên tục.
- Khóa màn hình hoặc chuyển app, xác nhận phiên dừng theo thiết kế bản đầu.
- Không nói thông tin bí mật khi thử. Nhật ký tín hiệu không chứa câu hỏi hoặc API key.

CI và simulator không thay thế kiểm thử Bluetooth, microphone, chứng chỉ thực tế hoặc đo pin trên iPhone.
