import SwiftUI

struct CaffeineView: View {
    @ObservedObject var caffeine: CaffeineController
    let language: String
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Caffeine", systemImage: caffeine.active ? "cup.and.saucer.fill" : "cup.and.saucer")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Toggle(L("Giữ máy thức", language: language), isOn: Binding(
                    get: { caffeine.active }, set: { $0 ? caffeine.start() : caffeine.stop() }))
                    .labelsHidden().toggleStyle(.switch).controlSize(.small)
            }
            HStack {
                Text(L(caffeine.active ? "Thời gian còn lại" : "Thời gian giữ thức", language: language))
                Spacer()
                Text(CaffeineTimer.clock(caffeine.active ? caffeine.remaining : CaffeineTimer.duration(minutes: caffeine.minutes)))
                    .monospacedDigit()
            }.font(.caption)
            Slider(value: $caffeine.minutes, in: 5...480, step: 5)
                .disabled(caffeine.active)
                .accessibilityLabel(L("Thời gian giữ thức", language: language))
            HStack { Text("5 min"); Spacer(); Text("8 h") }.font(.caption2).foregroundStyle(.secondary)
            Text(L("Giữ máy và màn hình thức khi mở nắp. Hết giờ chỉ tắt Caffeine; Mac Monitor vẫn chạy. Không ngăn ngủ khi gập nắp.", language: language))
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let error = caffeine.error { Text(L(error, language: language)).font(.caption).foregroundStyle(.orange) }
        }.padding(14).background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }
}
