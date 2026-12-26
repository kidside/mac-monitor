import AppKit
import SwiftUI
typealias ViewState<T> = SwiftUI.State<T>

@main enum ShelfTests {
    static func main() {
        var shake = ShelfShake()
        for i in 0...12 { precondition(!shake.sample(CGPoint(x:60*i,y:0),at:Double(i)*0.04,sensitivity:0.5)) }
        shake = ShelfShake()
        for (i,x) in [0,70,0,70,0].enumerated() {
            precondition(shake.sample(CGPoint(x:x,y:12),at:Double(i)*0.09,sensitivity:0.5) == (i==4))
        }
        let frame = CGRect(x:-1920,y:40,width:1920,height:1040)
        let size = CGSize(width:320,height:246)
        let origin = ShelfPolicy.origin(pointer:CGPoint(x:-10,y:1050),size:size,visible:frame)
        precondition(frame.contains(CGRect(origin:origin,size:size)))
        let state = ShelfState()
        func entry(_ value:String,_ type:NSPasteboard.PasteboardType) -> ShelfItem {
            let data = NSPasteboardItem()
            data.setString(value,forType:type)
            return ShelfItem(item:data)!
        }
        let item = entry("Hello",.string)
        let link = entry("https://example.org",.URL)
        state.append([item,link]);precondition(!state.canMove)
        state.finish([item.id],operation:[],requestedMove:false)
        precondition(state.items.count==2)
        state.pinned=true
        state.finish([item.id],operation:.copy,requestedMove:false)
        precondition(state.items.count==2)
        state.pinned=false
        state.finish([item.id],operation:.copy,requestedMove:false)
        precondition(state.items.count==1)
        state.reset()
        let file = entry("file:///tmp/mm-shelf-mock.txt",.fileURL)
        state.items = [file]
        precondition(state.canMove)
        state.move=true
        state.finish([file.id],operation:[],requestedMove:true)
        precondition(state.items.count==1)
        state.finish([file.id],operation:.move,requestedMove:true)
        precondition(state.items.isEmpty && !state.move)
        let key = "shelf.test." + UUID().uuidString
        let defaults = UserDefaults(suiteName:key)!
        defer { defaults.removePersistentDomain(forName:key) }
        let manager = ShelfManager(defaults:defaults)
        precondition(!manager.enabled && manager.shake && manager.autoClose)
        manager.sensitivity = 0.8
        precondition(ShelfManager(defaults:defaults).sensitivity == 0.8)
        print("PASS: shake, straight drag, secondary screen bounds, copy/move, cancellation, pinned shelf and settings")
    }
}
