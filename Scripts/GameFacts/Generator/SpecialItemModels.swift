import Foundation
import simd
import ToolSupport

/// Turns the polygons the game bakes for its special item models into the library's boxes with
/// texture rectangles, and checks that every box gives back the game's own corners.
func specialItemModels(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["specialItemModels"]
    var corners = [Face: [Point]]()
    for face in Face.allCases { corners[face] = try facts["faceCorners"][face.rawValue].array.map(point) }

    var file = SourceFile(.specialItemModels)
    file.add("// Actual baked polygons and static inventory poses; no bundled artwork.")
    file.add("enum GeneratedSpecialItemModels {")
    file.addTable("textures", "[String: String]",
                  try facts["textures"].object.sorted.map { "\(literal($0.name)): \(try identifier($0.value))" })
    file.add("    static let models: [String: [SpecialItemGeometry.Part]] = [")
    for (name, model) in try facts["models"].object.sorted {
        file.add("        \(literal(name)): [")
        for part in try model["parts"].array {
            file.add("            // \(try part["source"].string) \(try part["part"].string)")
            file.add("            \(try box(part, corners: corners)),")
        }
        file.add("        ],")
    }
    file.add("    ]")
    file.add("}")
    return [file]
}

private typealias Point = SIMD3<Double>

private enum Face: String, CaseIterable {
    case down, up, north, south, west, east

    var normal: Point {
        switch self {
        case .down: [0, -1, 0]
        case .up: [0, 1, 0]
        case .north: [0, 0, -1]
        case .south: [0, 0, 1]
        case .west: [-1, 0, 0]
        case .east: [1, 0, 0]
        }
    }
}

/// How the game places a box. A quarter-turn pose is applied to the corners themselves, which
/// leaves a box; any other pose is kept as a rotation for the library to apply.
private struct Pose {
    let scale: Double
    let translation: Point
    let angles: Point
    /// The rotation's columns, if every axis lands on an axis.
    let quarterTurn: [Point]?

    init(_ part: JSON) throws {
        let matrix = try part["matrix"].array.map { try $0.number }, scales = try point(part["scale"])
        guard matrix.count == 16, scales.min() > 0, near(scales, Point(repeating: scales.x)) else {
            throw ToolError("A special model is stretched, which a box can't show")
        }
        let scale = (scales.x + scales.y + scales.z) / 3
        let columns = (0..<3).map { Point(matrix[$0 * 4], matrix[$0 * 4 + 1], matrix[$0 * 4 + 2]) / scale }
        // `+ 0` turns a rounded -0 into 0.
        let rounded = columns.map { $0.rounded(.toNearestOrEven) + 0 }
        let isQuarterTurn = zip(columns, rounded).allSatisfy { near($0, $1, within: 0.000001) }
        if isQuarterTurn {
            let columnLengths = rounded.map { abs($0.x) + abs($0.y) + abs($0.z) }
            let rowLengths = (0..<3).map { row in rounded.reduce(0) { $0 + abs($1[row]) } }
            guard (columnLengths + rowLengths).allSatisfy({ $0 == 1 }) else {
                throw ToolError("A special model is turned in a way that isn't a rotation")
            }
        }
        let angles = try point(part["angles"])
        self.scale = scale
        translation = Point(matrix[12], matrix[13], matrix[14]) * 16
        self.angles = angles.replacing(with: 0, where: abs(angles) .< 0.000001)
        quarterTurn = isQuarterTurn ? rounded : nil
    }

    /// The part of the pose that the box's own corners include.
    func corner(_ point: Point) -> Point {
        turned(point) * scale + translation
    }

    func turned(_ point: Point) -> Point {
        guard let quarterTurn else { return point }
        return (0..<3).reduce(Point()) { $0 + quarterTurn[$1] * point[$1] }
    }

    /// Where the library's rotation, if there is one, puts a corner of the box.
    func posed(_ corner: Point) -> Point {
        guard quarterTurn == nil else { return corner }
        let offset = corner - translation
        var (x, y, z) = (offset.x, offset.y, offset.z)
        (y, z) = rotated(y, z, by: angles.x)
        (z, x) = rotated(z, x, by: angles.y)
        (x, y) = rotated(x, y, by: angles.z)
        return Point(x, y, z) + translation
    }

    var source: String {
        guard quarterTurn == nil else { return "nil" }
        let degrees = angles * 180 / Double.pi
        let turnedAxes = (0..<3).filter { angles[$0] != 0 }
        let rotation = if turnedAxes.count == 1 {
            ".axis(.\(["x", "y", "z"][turnedAxes[0]]), \(number(degrees[turnedAxes[0]])))"
        } else {
            ".eulerXYZ(\(vector(degrees)))"
        }
        return ".init(origin: \(vector(translation)), angles: \(rotation), rescale: false)"
    }
}

private func box(_ part: JSON, corners: [Face: [Point]]) throws -> String {
    let pose = try Pose(part)
    let polygons = try part["polygons"].array
    let points = try polygons.flatMap { try $0["vertices"].array }.map { pose.corner(try point($0["local"])) }
    guard let first = points.first else { throw ToolError("A special model has an empty box") }
    let low = points.reduce(first) { pointwiseMin($0, $1) }, high = points.reduce(first) { pointwiseMax($0, $1) }

    var faces = [(face: Face, source: String)]()
    for polygon in polygons {
        let normal = pose.turned(try point(polygon["normal"]))
        guard let face = Face.allCases.first(where: { near(normal, $0.normal) }), !faces.contains(where: { $0.face == face }) else {
            throw ToolError("A special model has an unknown or repeated face")
        }
        let vertices = try polygon["vertices"].array.map {
            (corner: pose.corner(try point($0["local"])), posed: try point($0["posed"]), uv: try texturePoint($0["uv"]))
        }
        let uvs = try corners[face]!.map { corner in
            let place = low + (high - low) * corner
            let found = vertices.filter { near(place, $0.corner) }.map(\.uv)
            guard let uv = found.first, found.allSatisfy({ near(uv, $0) }) else {
                throw ToolError("A special model's corner has no single texture position")
            }
            return uv
        }
        faces.append((face, ".\(face.rawValue): \(try textureRectangle(uvs))"))
        guard vertices.allSatisfy({ near(pose.posed($0.corner), $0.posed) }) else {
            throw ToolError("A special model's box isn't where the game draws it")
        }
    }

    let skin = try part["skinSize"].array.map { try $0.number }, material = try part["material"].string
    guard skin.count == 2, skin[0] > 0, skin[1] > 0 else { throw ToolError("A special model has no texture size") }
    guard ["primary", "plain", "front", "back", "left", "right"].contains(material) else {
        throw ToolError("Unknown special model material: \(material)")
    }
    return """
    .init(from: \(vector(low)), to: \(vector(high)), rotation: \(pose.source),
                  faces: \(list(faces.map(\.source))),
                  textureAspectRatio: \(number(skin[0] / skin[1])), material: .\(material))
    """
}

/// The rectangle and quarter turn that give a face's four corners their texture positions.
/// Several can; an unflipped rectangle wins, then the smallest turn.
private func textureRectangle(_ corners: [SIMD2<Double>]) throws -> String {
    var best: (order: (Int, Int, Int), uv: SIMD4<Double>)?
    for turns in 0..<4 {
        let start = corners[(4 - turns) % 4], end = corners[(6 - turns) % 4]
        let rectangle: [SIMD2<Double>] = [start, [start.x, end.y], end, [end.x, start.y]]
        guard (0..<4).allSatisfy({ near(corners[$0], rectangle[($0 + turns) % 4]) }) else { continue }
        let order = (start.x > end.x ? 1 : 0, start.y > end.y ? 1 : 0, turns)
        if best == nil || order < best!.order { best = (order, SIMD4(lowHalf: start, highHalf: end) * 16) }
    }
    guard let best else { throw ToolError("A special model's texture isn't a turned rectangle") }
    return ".init(uv: \(vector(best.uv)), rotation: \(best.order.2 * 90))"
}

private func point(_ value: JSON) throws -> Point {
    let numbers = try value.array.map { try $0.number }
    guard numbers.count == 3 else { throw ToolError("A special model's point needs three numbers") }
    return Point(numbers)
}

private func texturePoint(_ value: JSON) throws -> SIMD2<Double> {
    let numbers = try value.array.map { try $0.number }
    guard numbers.count == 2 else { throw ToolError("A special model's texture position needs two numbers") }
    return SIMD2(numbers)
}

/// One quarter turn takes the first axis to the second.
private func rotated(_ first: Double, _ second: Double, by angle: Double) -> (Double, Double) {
    let cosine = cos(angle), sine = sin(angle)
    return (cosine * first - sine * second, sine * first + cosine * second)
}

private func near(_ first: Point, _ second: Point, within tolerance: Double = 0.00004) -> Bool {
    abs(first - second).max() <= tolerance
}

private func near(_ first: SIMD2<Double>, _ second: SIMD2<Double>) -> Bool {
    abs(first - second).max() <= 0.000001
}

private func number(_ value: Double) -> String {
    value == 0 ? "0" : value.description
}

private func vector<Vector: SIMD>(_ value: Vector) -> String where Vector.Scalar == Double {
    "SIMD\(Vector.scalarCount)(\(value.indices.map { number(value[$0]) }.joined(separator: ", ")))"
}
