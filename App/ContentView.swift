import SwiftUI
import HeadphoneCore

struct ContentView: View {
    @ObservedObject var model: AppModel
    @State private var showSettings = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 14) {
                        Image(systemName: model.conversation.phase == .recording ? "waveform" : "headphones")
                            .font(.largeTitle).foregroundStyle(.cyan)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(model.stateLabel).font(.title3.bold())
                            Text("Gemini · High · Từng câu độc lập").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    Text(model.message).font(.callout).frame(maxWidth: .infinity, alignment: .leading)
                        .padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    Text(model.route).font(.caption).foregroundStyle(.secondary)
                    if !model.active && !model.preparing {
                        Toggle("Chỉ kiểm tra tín hiệu tai nghe", isOn: $model.diagnostic)
                        Button(action: model.start) {
                            Label(model.diagnostic ? "Bật kiểm tra" : "Bật phiên", systemImage: "power")
                                .frame(maxWidth: .infinity).padding(.vertical, 8)
                        }.buttonStyle(.borderedProminent)
                    } else {
                        if !model.diagnostic {
                            Button(action: model.trigger) {
                                Label(model.triggerLabel, systemImage: "hand.tap")
                                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                            }.buttonStyle(.borderedProminent)
                                .disabled(model.preparing || model.conversation.phase == .processing)
                        }
                        Button("Dừng phiên", role: .destructive, action: model.stop).buttonStyle(.bordered)
                    }
                    if model.active {
                        Label("Màn hình đang được giữ sáng. Đặt độ sáng phù hợp để giảm hao pin.", systemImage: "sun.max")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if !model.question.isEmpty { textCard("Câu hỏi", text: model.question, icon: "mic") }
                    if !model.answer.isEmpty {
                        textCard("Câu trả lời", text: model.answer, icon: "sparkles")
                        if model.truncated { Text("Câu trả lời có thể đã chạm giới hạn đầu ra.").font(.caption).foregroundStyle(.orange) }
                    }
                    DisclosureGroup("Nhật ký tín hiệu · \(model.events.count)") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Không ghi nội dung câu hỏi hoặc API key vào nhật ký.").font(.caption).foregroundStyle(.secondary)
                            Button("Xóa nhật ký", action: model.clearEvents).font(.caption)
                            ForEach(model.events.reversed()) { event in
                                HStack {
                                    Text(event.date, style: .time).monospacedDigit()
                                    Text(event.message)
                                }.font(.caption)
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                    }
                    Text("Hỗ trợ tai nghe tương thích của mọi hãng. Lệnh điều khiển phụ thuộc tai nghe và iOS. Tăng âm lượng hai lần không hoạt động khi đã ở mức tối đa và có thể nhận cả thay đổi âm lượng từ nguồn khác.")
                        .font(.footnote).foregroundStyle(.secondary)
                }.padding(20)
            }
            .navigationTitle("Headphone AI")
            .toolbar { Button { showSettings = true } label: { Image(systemName: "gearshape") }.accessibilityLabel("Cài đặt") }
            .sheet(isPresented: $showSettings) { SettingsView(model: model) }
        }.tint(.teal)
    }
    private func textCard(_ title: String, text: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon).font(.headline)
            Text(text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
        }.padding().background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }
}
