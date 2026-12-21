import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var key = KeychainStore.load()
    @State private var status = ""
    var body: some View {
        NavigationStack {
            Form {
                if model.active || model.preparing { Text("Dừng phiên trước khi thay đổi cài đặt.").foregroundStyle(.orange) }
                Section("Gemini API") {
                    SecureField("API key cá nhân", text: $key).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button("Lưu API key trên thiết bị") {
                        do { try KeychainStore.save(key); status = key.isEmpty ? "Đã xóa API key." : "Đã lưu trong Keychain." }
                        catch { status = error.localizedDescription }
                    }
                    if !status.isEmpty { Text(status).font(.caption) }
                    TextField("Model", text: $model.settings.model).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Text("Mức suy luận High. Model mặc định gemini-helium. Quyền truy cập phụ thuộc tài khoản API, không dùng gói đăng ký app Gemini để xác thực.").font(.caption)
                }
                Section("Điều khiển tai nghe") {
                    Picker("Cách kích hoạt", selection: $model.settings.mode) {
                        ForEach(TriggerMode.allCases) { Text($0.title).tag($0.rawValue) }
                    }
                    Stepper("Hai lần tăng trong \(model.settings.pairWindow, specifier: "%.1f") giây", value: $model.settings.pairWindow, in: 0.3...2, step: 0.1)
                    Text("Lệnh chuyển bài chỉ được ghi vào nhật ký, không kích hoạt hỏi AI. Không phát âm thanh im lặng để giữ quyền điều khiển media.").font(.caption)
                }
                Section("Ghi âm") {
                    Stepper("Dừng sau \(model.settings.silence, specifier: "%.1f") giây ngừng nói", value: $model.settings.silence, in: 1...5, step: 0.5)
                    Stepper("Tối đa \(Int(model.settings.maximum)) giây mỗi câu", value: $model.settings.maximum, in: 15...60, step: 5)
                    Text("Sau 10 giây không nhận được lời nói, lượt thu sẽ kết thúc. Mic tai nghe phải được iOS nhận diện.").font(.caption)
                }
                Section("Quyền riêng tư và giới hạn") {
                    Text("Lời nói được Speech của Apple nhận dạng, có thể cần xử lý trực tuyến. Văn bản câu hỏi được gửi tới Google Gemini. Không ghi âm hoặc lưu hội thoại liên tục. API key nằm trong Keychain của thiết bị.")
                    Text("Mỗi câu hỏi độc lập và yêu cầu API đặt store=false. Chính sách dữ liệu của nhà cung cấp vẫn áp dụng. Dùng Wi-Fi hoặc dữ liệu di động và có thể phát sinh phí API.")
                    Text("App giữ màn hình sáng khi phiên bật. Vào nền hoặc ngắt tai nghe sẽ dừng phiên. Chưa có cam kết mức tiêu thụ pin hoặc khả năng nhận lệnh trên mọi mẫu tai nghe.")
                }.font(.footnote)
            }
            .disabled(model.active || model.preparing)
            .navigationTitle("Cài đặt")
            .toolbar { Button("Xong") { dismiss() } }
        }
    }
}
