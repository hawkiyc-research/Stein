import SwiftUI
import AppKit
import SteinCore

extension Color {
    static let pine = Color(red:0.022,green:0.235,blue:0.147)
    static let shade = Color(red:0.009,green:0.124,blue:0.09)
    static let ink = Color(red:0.034,green:0.145,blue:0.097)
    static let cream = Color(red:1,green:0.973,blue:0.89)
    static let mint = Color(red:0.64,green:0.94,blue:0.73)
    static let gold = Color(red:1,green:0.72,blue:0.16)
    static let rust = Color(red:0.56,green:0.095,blue:0.042)
    static let bronze = Color(red:0.47,green:0.25,blue:0.03)
}

@MainActor enum Art {
    static func load(_ name:String, source:String) -> NSImage? {
        if let url = Bundle.main.url(forResource:name, withExtension:"png") { return NSImage(contentsOf:url) }
        #if DEBUG
        return NSImage(contentsOfFile:FileManager.default.currentDirectoryPath + "/Design/" + source)
        #else
        return nil
        #endif
    }
    static let original = load("Selection",source:"Stein-update-selection.png")
    static let icon = load("Mug",source:"BrewBell-D.png") ?? NSApp.applicationIconImage!
    // Only the landscape and decorative sprites are drawn from the design board.
    // All type, controls, selection and progress data are live views.
    static func sprite(_ frame: CGRect, maskPaper: Bool = true) -> NSImage {
        guard let cg = original?.cgImage(forProposedRect:nil, context:nil,hints:nil)?.cropping(to:frame) else { return NSImage(size:frame.size) }
        // Let the live list background show through the paper around each pixel glyph.
        let glyph = maskPaper ? cg.copy(maskingColorComponents:[222,255,205,255,174,248]) : nil
        return NSImage(cgImage:glyph ?? cg,size:frame.size)
    }
    static let scene = sprite(CGRect(x:560,y:100,width:858,height:231),maskPaper:false)
    static let parcel = sprite(CGRect(x:204,y:682,width:124,height:92))
    static let picture = sprite(CGRect(x:212,y:565,width:120,height:96))
    static let artwork: [String: NSImage] = [
        "tendedero": sprite(CGRect(x:184,y:457,width:170,height:92)),
        "xnviewmp": picture,
        "git": sprite(CGRect(x:201,y:786,width:142,height:92)),
        "wget": parcel
    ]
}

struct Banner: View {
    let title: String
    var subtitle: String = ""
    var compact = false
    var body: some View {
        VStack(spacing:0) {
            Text("Stein").font(.system(size:14,weight:.semibold)).foregroundStyle(Color.cream)
                .frame(maxWidth:.infinity).frame(height:32).background(Color.pine.opacity(0.76))
                .overlay(alignment:.bottom) { Rectangle().fill(.white.opacity(0.24)).frame(height:1) }
            GeometryReader { geo in
                let size: CGFloat = compact ? 59 : 87
                let w = geo.size.width
                ZStack(alignment:.leading) {
                    Color(red:0,green:0.164,blue:0.11)
                    Image(nsImage:Art.scene).resizable().interpolation(.none).scaledToFill()
                        .frame(width:w * 0.64,height:geo.size.height,alignment:.trailing)
                        .clipped()
                        .mask(LinearGradient(stops:[.init(color:.clear,location:0),.init(color:.black,location:0.27)],startPoint:.leading,endPoint:.trailing))
                        .frame(maxWidth:.infinity,alignment:.trailing)
                    LinearGradient(stops:[.init(color:.shade,location:0.07),.init(color:.shade.opacity(0.82),location:0.35),
                                          .init(color:.clear,location:0.71)],startPoint:.leading,endPoint:.trailing)
                    HStack(spacing:compact ? 12 : 17) {
                        Image(nsImage:Art.icon).resizable().interpolation(.high).frame(width:size,height:size)
                            .shadow(color:.black.opacity(0.32),radius:3,y:3).accessibilityHidden(true)
                        VStack(alignment:.leading,spacing:5) {
                            Text(title).font(.system(size:compact ? 26 : 34,weight:.bold)).foregroundStyle(Color.cream)
                                .lineLimit(2).minimumScaleFactor(0.65)
                            if !subtitle.isEmpty {
                                Text(subtitle).font(.system(size:compact ? 13 : 16,weight:.semibold))
                                    .foregroundStyle(Color.mint).lineLimit(2).minimumScaleFactor(0.75)
                            }
                        }
                        .shadow(color:.black.opacity(0.6),radius:1,y:1)
                        .frame(maxWidth:w*0.46,alignment:.leading)
                    }.padding(.leading,compact ? 20 : 27)
                }.clipped()
            }.frame(height:compact ? 90 : 125)
            Rectangle().fill(Color.gold).frame(height:2)
        }
    }
}

struct Surface<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        content()
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .foregroundStyle(Color.ink)
            .background(LinearGradient(colors:[.cream,Color(red:0.955,green:0.908,blue:0.813)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .clipShape(RoundedRectangle(cornerRadius:11))
            .overlay(RoundedRectangle(cornerRadius:11).strokeBorder(Color.white.opacity(0.6),lineWidth:2))
            .overlay(RoundedRectangle(cornerRadius:9).inset(by:2).strokeBorder(Color.bronze.opacity(0.35),lineWidth:1))
            .shadow(color:.black.opacity(0.30),radius:2,y:2)
    }
}

struct SteinButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        let colors: [Color] = !enabled ? [.gray.opacity(0.6),Color(white:0.25)]
            : primary ? [Color(red:1,green:0.83,blue:0.32), .gold,Color(red:0.91,green:0.51,blue:0.01)]
                      : [Color(red:0.29,green:0.46,blue:0.30),Color(red:0.07,green:0.255,blue:0.16)]
        return configuration.label
            .font(.system(size:16,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal,primary ? 23 : 17).frame(minWidth:78,minHeight:36)
            .foregroundStyle(!enabled ? Color(white:0.74) : primary ? .ink : .cream)
            .background(LinearGradient(colors:colors,startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(
                LinearGradient(colors:[Color.cream.opacity(enabled ? 1:0.4),Color.mint.opacity(enabled ? 0.5:0.1)],startPoint:.top,endPoint:.bottom),lineWidth:1.2))
            .shadow(color:.black.opacity(0.35),radius:configuration.isPressed ? 0 : 2,y:2)
            .offset(y:configuration.isPressed ? 1 : 0)
            .brightness(configuration.isPressed ? -0.1 : 0)
            .contentShape(Rectangle())
    }
}

struct PromptView: View {
    let title, message, detail, negative, positive: String
    let reply: (Bool) -> Void
    var body: some View {
        VStack(spacing:0) {
            Banner(title:title,compact:true)
            Surface {
                ScrollView {
                    VStack(spacing:10) {
                        Text(message).font(.title3.bold()).textSelection(.enabled)
                        Text(detail).font(.system(size:14,weight:.medium)).textSelection(.enabled)
                    }.frame(maxWidth:.infinity).multilineTextAlignment(.center).padding(16)
                }.defaultScrollAnchor(.center)
            }.padding(.horizontal,13).padding(.top,12)
            HStack {
                Button(negative) { reply(false) }.buttonStyle(SteinButtonStyle()).keyboardShortcut(.cancelAction)
                Spacer()
                Button(positive) { reply(true) }.buttonStyle(SteinButtonStyle(primary:true))
            }.padding(16)
        }.background(Color.pine).ignoresSafeArea()
    }
}
