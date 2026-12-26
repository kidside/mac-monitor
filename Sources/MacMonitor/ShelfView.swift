import SwiftUI
import AppKit

struct ShelfSettings: View {
    @ObservedObject var manager:ShelfManager
    let accent:Color
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            Toggle(isOn:$manager.enabled) {
                Label("Drop Shelf",systemImage:"tray.full").font(.headline)
            }.toggleStyle(.switch)
            Text(L("Lắc chuột khi kéo tệp hoặc nhấn ⌥ D để mở khay tại con trỏ."))
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            if manager.enabled && manager.conflict {
                Label(L("⌥ D đang bận. Hãy đổi phím tắt ở ứng dụng khác rồi bật lại Drop Shelf."),systemImage:"exclamationmark.triangle").foregroundStyle(.orange)
            }
            Divider()
            VStack(alignment:.leading,spacing:12) {
                Toggle(L("Lắc chuột để mở khay"),isOn:$manager.shake)
                HStack {
                    Text(L("Độ nhạy"))
                    Slider(value:$manager.sensitivity,in:0...1).accessibilityLabel(L("Độ nhạy"))
                }.disabled(!manager.shake)
                Toggle(L("Tự đóng khay khi kéo ra thành công"),isOn:$manager.autoClose)
                Toggle(L("Cho phép nhiều khay"),isOn:$manager.multiple)
                Toggle(L("Hiện trên mọi màn hình nền"),isOn:$manager.spaces)
            }.toggleStyle(.switch).controlSize(.small).disabled(!manager.enabled)
            Divider()
            Label(L("Sao chép mặc định"),systemImage:"doc.on.doc").font(.headline)
            Text(L("Kéo từng mục hoặc kéo cả khay. Đánh dấu Cắt để di chuyển tệp trong Finder. Nhấn Esc để đóng khay đang chọn."))
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }.tint(accent).padding(16).background(accent.opacity(0.07),in:RoundedRectangle(cornerRadius:14))
    }
}

struct ShelfView:View {
    @ObservedObject var state:ShelfState
    private var tint:Color { state.move ? .orange : .teal }
    private var summary:String {
        let bytes = state.items.compactMap(\.bytes)
        let count = L("\(state.items.count) mục")
        return bytes.count == state.items.count ? count + " · " + ByteCountFormatter.string(fromByteCount:bytes.reduce(0,+),countStyle:.file) : count
    }
    var body:some View {
        VStack(spacing:9) {
            HStack {
                Image(systemName:"tray.full.fill").foregroundStyle(tint)
                Text("Drop Shelf").font(.headline).frame(maxWidth:.infinity,alignment:.leading).overlay(ShelfTitleBar())
                Button { state.pinned.toggle() } label: { Image(systemName:state.pinned ? "pin.fill":"pin") }
                    .foregroundStyle(state.pinned ? tint : .secondary).help(L("Ghim khay"))
                Button { state.dismiss() } label: { Image(systemName:"xmark.circle.fill") }.help(L("Đóng khay"))
            }.buttonStyle(.plain)
            if state.items.isEmpty {
                VStack(spacing:8) {
                    Image(systemName:"arrow.down.to.line").font(.title).foregroundStyle(tint)
                    Text(L("Thả tệp, ảnh, liên kết hoặc văn bản")).font(.callout)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(tint.opacity(0.07),in:RoundedRectangle(cornerRadius:10))
                    .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(tint.opacity(0.6),style:StrokeStyle(lineWidth:1,dash:[5,4])))
            } else {
                HStack {
                    Image(systemName:"square.stack.3d.up")
                    Text(summary).fontWeight(.medium)
                    Spacer()
                    Text(L("Kéo tất cả")).font(.caption.bold())
                }.padding(8).foregroundStyle(tint).background(tint.opacity(0.13),in:RoundedRectangle(cornerRadius:8))
                    .overlay(ShelfHandle(state:state))
                ScrollView {
                    LazyVStack(spacing:5) {
                        ForEach(state.items) { entry in
                            HStack {
                                HStack {
                                    Image(nsImage:entry.icon).resizable().scaledToFit().frame(width:28,height:28)
                                    Text(verbatim:entry.name).lineLimit(1).truncationMode(.middle)
                                    Spacer()
                                }.overlay(ShelfHandle(state:state,single:entry.id))
                                Button { state.remove([entry.id]) } label: { Image(systemName:"xmark").font(.caption) }
                                    .buttonStyle(.plain).help(L("Bỏ khỏi khay"))
                            }.padding(.horizontal,4)
                        }
                    }
                }.frame(maxHeight:.infinity)
            }
            Divider()
            HStack {
                Toggle(L("Cắt"),isOn:$state.move).toggleStyle(.checkbox).disabled(!state.canMove || state.dragging)
                Spacer()
                Text(state.warning ? L("Kiểm tra thư mục đích") : state.move ? L("Di chuyển") : L("Sao chép"))
                    .font(.caption.bold()).foregroundStyle(state.warning ? Color.orange : tint)
            }
        }.padding(14).frame(width:320,height:246)
            .background(.regularMaterial,in:RoundedRectangle(cornerRadius:16))
            .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(tint.opacity(state.hover || state.move ? 1:0.4),lineWidth:state.hover ? 3:1.5))
            .onReceive(NotificationCenter.default.publisher(for:Notification.Name("MacMonitorLanguageChanged"))) { _ in
                state.language = UserDefaults.standard.string(forKey:"appLanguage") ?? "automatic"
            }
    }
}

private struct ShelfTitleBar:NSViewRepresentable {
    final class Bar:NSView {
        override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
        override func mouseDown(with event:NSEvent) { window?.makeKey(); window?.performDrag(with:event) }
    }
    func makeNSView(context:Context)->Bar { Bar() }
    func updateNSView(_ view:Bar,context:Context) {}
}
