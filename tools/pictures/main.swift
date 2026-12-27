import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
// render <сцена>[:day|night][:слой] <проб> <файл.png> [масштаб] [ШxВ]
// render sheet <лист.png> <столбцы> <ширина кадра> <файлы…>
setvbuf(stdout, nil, _IOLBF, 0)
let A = CommandLine.arguments
func load(_ p: String) -> CGImage { guard let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil), let i = CGImageSourceCreateImageAtIndex(s, 0, nil) else { print("не открыть", p); exit(1) }; return i }
if A.count > 5, A[1] == "sheet", let cols = Int(A[3]), let w = Int(A[4]) {
    let pics = A[5...].map(load), h = pics.map { $0.height * w / $0.width }.max()!, gap = 8, rows = (pics.count + cols - 1) / cols
    let W = cols * (w + gap) - gap, H = rows * (h + gap) - gap
    let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.interpolationQuality = .high; c.setFillColor(CGColor(gray: 1, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
    for (k, p) in pics.enumerated() { let ph = p.height * w / p.width; c.draw(p, in: CGRect(x: (k % cols) * (w + gap), y: H - (k / cols) * (h + gap) - ph, width: w, height: ph)) }
    let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: A[2]) as CFURL, UTType.png.identifier as CFString, 1, nil)!; CGImageDestinationAddImage(d, c.makeImage()!, nil); CGImageDestinationFinalize(d); exit(0)
}
let name = A.count > 1 ? A[1].split(separator: ":").map(String.init) : []
guard A.count >= 4, let first = name.first, let make = SCENES[first], let spp = Int(A[2]) else {
    print("render <\(SCENES.keys.sorted().joined(separator: "|"))>[:day|night][:слой] <проб> <файл.png> [масштаб] [ШxВ]"); exit(2) }
let k = A.count > 4 ? Float(A[4])! : 1, size = (A.count > 5 ? A[5] : "1200x675").split(separator: "x").map { Float($0)! }
render(make(Look(night: name.contains("night"), layer: name.count > 2 ? name[2] : "all")), Int(size[0] * k), Int(size[1] * k), spp: spp, to: A[3])
