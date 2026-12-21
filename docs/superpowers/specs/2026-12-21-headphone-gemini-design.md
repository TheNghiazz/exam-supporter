# Thiết kế app iOS hỏi Gemini qua tai nghe

## Trạng thái

Người dùng đã duyệt thiết kế và yêu cầu tiếp tục triển khai, đồng thời mở rộng thành tai nghe tương thích của mọi hãng. Repository được cung cấp là `https://github.com/TheNghiazz/exam-supporter.git` và đang trống khi kiểm tra ban đầu.

## Mục tiêu đã thống nhất

- App phục vụ cá nhân trên iPhone, sử dụng tai nghe Bluetooth tương thích của mọi hãng.
- Người dùng mở sẵn app, giữ màn hình sáng và để điện thoại ở xa trong phạm vi Bluetooth.
- Dùng mic tai nghe để thu từng câu hỏi, chuyển thành văn bản rồi gửi Gemini API.
- Mong muốn dùng Gemini Helium với mức suy luận High.
- Mỗi câu hỏi độc lập. Không gửi lịch sử hội thoại.
- Khi nhận được kết quả, phát âm báo và chờ thao tác tai nghe mới đọc.
- Khi đang đọc, thao tác tai nghe tạm dừng hoặc đọc tiếp.
- Không có thao tác bỏ qua câu trả lời để bắt đầu câu hỏi mới.
- Người dùng không có Mac, muốn GitHub Actions build IPA để tự thử sau.
- Người dùng có chứng chỉ ký. Loại chứng chỉ và provisioning profile phải được kiểm tra khi cấu hình ký.

## Các phương án điều khiển

### Phương án khuyến nghị cho bản đầu

App có chế độ theo dõi thay đổi âm lượng, chế độ nhận remote media commands và màn hình chẩn đoán. Người dùng chọn chế độ hoạt động sau khi thử trên thiết bị thật. Cả hai chế độ tạo ra một sự kiện kích hoạt chung cho bộ điều khiển hội thoại.

Theo dõi âm lượng chỉ phản ánh giá trị âm lượng đầu ra. Không được khẳng định đó là sự kiện cảm biến chạm, nút tai nghe hoặc là nguồn duy nhất gây thay đổi. Khi âm lượng đã tối đa, thao tác tăng tiếp có thể không làm thay đổi giá trị. Khi âm lượng đầu ra thay đổi do nguồn khác, app có thể nhận nhầm. Không tự khôi phục mức âm lượng vì việc đó thay đổi lựa chọn nghe của người dùng và có thể tạo thêm sự kiện.

Remote media commands được tiếp nhận theo cơ chế điều phối của iOS. Việc app đang hiển thị không bảo đảm app nhận mọi lệnh của phụ kiện. Không phát âm thanh im lặng liên tục để giả lập phiên media. Không tuyên bố đã đọc được dữ liệu cảm biến tai nghe.

### Các lựa chọn còn lại

- Chỉ dùng remote media commands giúp thao tác không làm thay đổi âm lượng, nhưng có thể không nhận được lệnh trong một số trạng thái audio session.
- Chỉ dùng tăng âm lượng hai lần đơn giản hơn, nhưng bị giới hạn ở âm lượng tối đa và không xác định được nguồn thay đổi. Không chọn làm phương án duy nhất trước khi kiểm thử.

## Phạm vi bản đầu được đề xuất

SwiftUI cho giao diện. AVFoundation quản lý đường âm thanh, thu âm và đọc văn bản. Speech framework thực hiện nhận dạng tiếng Việt. URLSession gửi yêu cầu tới Gemini API. Keychain lưu API key trên máy. Không cần backend cho bản cá nhân này.

Các giá trị dưới đây là mặc định thiết kế đề xuất, có thể thay đổi trong cài đặt.

- iOS tối thiểu 17.
- Hai lần tăng âm lượng trong 0,8 giây tạo một kích hoạt. Sau khi nhận cặp, xóa cặp để không đếm chồng lên lần tăng thứ ba.
- Tự dừng ghi âm sau 2 giây không có tiến triển nhận dạng, tính sau khi đã nhận được lời nói đầu tiên.
- Nếu không nhận được lời nói sau 10 giây, dừng và báo không nghe được câu hỏi.
- Một lượt ghi âm tối đa 60 giây.
- Yêu cầu Gemini hết thời gian chờ sau 120 giây. Không tự gửi lại để tránh tính phí lặp.
- Giới hạn đầu ra mặc định 2.048 token và hiển thị nếu câu trả lời bị cắt bởi giới hạn.
- Giới hạn nhật ký chẩn đoán 200 sự kiện trong bộ nhớ, không chứa câu hỏi, câu trả lời hoặc API key.

## Kiến trúc và trách nhiệm

### Bộ nhận tín hiệu

Quan sát âm lượng đầu ra và đăng ký các remote commands được hỗ trợ. Ghi loại sự kiện, thời điểm và giá trị âm lượng vào nhật ký. Tách thuật toán nhận hai lần tăng âm lượng để kiểm thử bằng dữ liệu giả. Không tự kích hoạt chức năng khi người dùng chỉ đang kiểm tra tín hiệu trong chế độ chẩn đoán.

### Bộ điều khiển trạng thái

Nhận một sự kiện kích hoạt và chuyển trạng thái theo bảng dưới. Chỉ cho phép một lượt thu âm hoặc một yêu cầu AI tại cùng thời điểm. Sau khi ứng dụng mất hoạt động hoặc đường âm thanh bị gián đoạn, kiểm tra lại quyền và đường mic trước khi tiếp tục. Không âm thầm chuyển sang ghi âm bằng mic iPhone khi mất mic tai nghe.

| Trạng thái | Tác dụng của kích hoạt |
|---|---|
| Chờ câu hỏi | Phát âm báo rồi bắt đầu ghi âm |
| Đang ghi âm | Kết thúc thu, hoàn tất nhận dạng rồi gửi câu hỏi |
| Đang nhận dạng hoặc gửi AI | Bỏ qua kích hoạt, không tạo yêu cầu trùng |
| Có kết quả chưa đọc | Bắt đầu đọc |
| Đang đọc | Tạm dừng |
| Đọc tạm dừng | Đọc tiếp |
| Lỗi | Xác nhận lỗi và trở về chờ, không tự gửi lại câu cũ |

Đọc xong thì trở về chờ câu hỏi. Văn bản gần nhất vẫn hiển thị đến khi bắt đầu lượt mới. Không có chức năng phát lại câu trả lời cũ trong bản đầu.

### Thu âm và nhận dạng

Xin quyền mic và nhận dạng lời nói khi người dùng bật chức năng lần đầu. Hiển thị tên mic thực tế từ audio route, ưu tiên đầu vào Bluetooth hỗ trợ mic. Nếu không có mic tai nghe, báo rõ và giữ trạng thái chưa sẵn sàng.

Phát xong âm báo bắt đầu mới thu để giảm khả năng âm báo đi vào bản nhận dạng. Hiển thị bản nhận dạng tạm thời. Hết lượt thu thì hoàn tất bản nhận dạng và chỉ gửi văn bản không rỗng. Dừng và hủy audio engine, recognition task khi cần, giải phóng mic trong lúc chờ và đọc trả lời.

Speech framework có thể cần kết nối mạng tùy ngôn ngữ và thiết bị. Không hứa nhận dạng hoàn toàn offline. Hiển thị ghi chú về việc lời nói có thể được dịch vụ nhận dạng của Apple xử lý. Người dùng chủ động bật tính năng và có thể dừng phiên bằng nút trong app.

### Gemini client

API key do người dùng nhập trong app, lưu Keychain và không đưa vào source, CI hoặc log. Gọi endpoint chính thức bằng HTTPS. Model là cấu hình có thể sửa, mặc định theo lựa chọn Gemini Helium, mức suy luận High.

Khi triển khai phải đối chiếu tài liệu chính thức hiện hành để xác nhận model ID, endpoint và schema tham số High. Không coi model trong Gemini Live là tương đương. Nếu model không khả dụng với tài khoản, hiển thị lỗi và cho phép sửa cấu hình. Không âm thầm đổi model hoặc hạ mức suy luận.

Mỗi request chỉ chứa câu hỏi hiện tại và chỉ dẫn trả lời tiếng Việt. Xử lý riêng lỗi thiếu key, không được cấp quyền model, hết hạn mức, mất mạng, timeout, phản hồi trống và nội dung bị chặn. Không phát âm báo thành công cho phản hồi lỗi.

### Đọc kết quả

Khi có văn bản hợp lệ, phát âm báo ngắn rồi giữ im lặng cho đến khi có kích hoạt. AVSpeechSynthesizer đọc tiếng Việt bằng giọng khả dụng trên máy. Tạm dừng và tiếp tục qua cùng sự kiện điều khiển. Mất kết nối tai nghe thì dừng đọc và thông báo trên giao diện, không tự phát câu trả lời ra loa iPhone.

### Giao diện

Một màn hình chính hiển thị trạng thái, mic đang dùng, câu hỏi và câu trả lời gần nhất. Có nút kích hoạt bằng tay để tách lỗi tai nghe khỏi lỗi xử lý. Có nút dừng phiên chủ động trên màn hình, chức năng này không được gán vào tai nghe.

Cài đặt chứa API key, model, lựa chọn nhận tín hiệu và tham số thời gian. Chế độ chẩn đoán cho phép quan sát sự kiện mà không gửi API. Khi phiên đang bật, app yêu cầu giữ màn hình sáng và nhắc về tác động lên pin. Không hứa tiết kiệm pin khi chưa đo trên máy thật.

## Build và ký trên GitHub

GitHub Actions sử dụng macOS runner có Xcode. Workflow kiểm tra mã và chạy unit tests trên simulator trước khi archive cho thiết bị iOS. Workflow build bản có ký được khởi chạy thủ công. Không đưa signing secrets vào workflow từ pull request không tin cậy.

Chứng chỉ P12, mật khẩu và provisioning profile được nhập qua GitHub Secrets của repository. CI dùng keychain tạm, cài profile tạm và dọn khi kết thúc kể cả khi build lỗi. Không in dữ liệu ký vào log hoặc tải chúng lên artifact.

Export method phải phù hợp loại chứng chỉ và profile thực tế. Chứng chỉ riêng lẻ chưa đủ để bảo đảm IPA chạy trên thiết bị. Với phân phối cần đăng ký thiết bị, profile phải chứa UDID iPhone thử nghiệm. App identifier và bundle identifier phải khớp profile.

IPA và hướng dẫn cài đặt được tải lên artifact với thời hạn lưu đề xuất 7 ngày. Bản không ký có thể phục vụ kiểm tra build, nhưng không được trình bày như bản cài chạy ngay trên iPhone.

Không có quyền xem hoặc sử dụng thông tin ký cho đến khi người dùng cấu hình chúng trong GitHub. Thiếu secrets không ngăn phần kiểm tra mã và simulator tests, nhưng ngăn xuất bản IPA có ký.

## Kế hoạch kiểm chứng

- Unit tests cho nhận hai lần tăng âm lượng, trường hợp quá thời gian, giảm âm lượng, reset cặp và chống đếm chồng.
- Unit tests cho mọi chuyển trạng thái, bỏ qua thao tác khi đang xử lý, tạm dừng, tiếp tục và lỗi.
- Tests Gemini client bằng URLProtocol giả lập, không gọi API trả phí trong CI.
- Xác nhận yêu cầu độc lập không chứa lượt hội thoại trước và log không chứa key hoặc nội dung lời nói.
- Kiểm tra workflow tạo được archive và IPA có ký khi thông tin ký hợp lệ.
- Người dùng thử tai nghe trên iPhone thật sau khi tải IPA. Simulator và CI không thể xác nhận tín hiệu tai nghe Bluetooth thực tế.
- Thử mic tai nghe, âm lượng tối đa, đổi audio route, ngắt kết nối, cuộc gọi đến, tạm dừng đọc và thao tác lặp nhanh.

## Tiêu chí nghiệm thu

Một cách kích hoạt được kiểm chứng với tai nghe thực tế trên iPhone thật. Thu đúng mic, gửi một câu hỏi độc lập, báo khi có kết quả và chỉ đọc sau thao tác tiếp theo. Tạm dừng và đọc tiếp hoạt động. Không thu mic liên tục khi chờ. Không có bí mật trong repository hoặc artifact.

## Ngoài phạm vi

Điều khiển giao diện app Gemini, Gemini Live, truy cập trực tiếp cảm biến tai nghe, đánh thức từ app đã bị đóng, giữ lịch sử, tài khoản nhiều người dùng, server riêng, bỏ qua câu trả lời qua tai nghe và cam kết giảm pin chưa đo lường.

## Những điểm cần xác nhận bằng triển khai và thử nghiệm

- Tín hiệu tai nghe gửi được ở từng trạng thái của audio session.
- Loại chứng chỉ, profile và quyền cài trên iPhone cụ thể.
- Model Gemini thực tế tài khoản API được truy cập và schema chính thức tại thời điểm viết mã.

Các điểm trên là hạng mục kiểm chứng cụ thể. Chúng không được coi là tính năng đã hoạt động khi chỉ hoàn thành mã nguồn hoặc CI.

