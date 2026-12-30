import ToolSupport

/// A border's initial settings, and how older saves of one differ, from the game's own code. The upgrades run on made-up
/// saves, so a new unit or conversion stops the run instead of being assumed.
func borderFacts(asking game: Minecraft, currentVersion: Int) throws -> JSON.Object {
    func initial(_ setting: String) throws -> JSON {
        try game.value("net.minecraft.world.level.border.WorldBorder$Settings", "DEFAULT", setting)
    }
    for setting in ["centerX", "centerZ", "lerpTime"] {
        try check(initial(setting).number == 0, "\(setting) starts at 0")
    }

    let steps = try game.steps()
    func version(of name: String) throws -> Int {
        let found = steps.filter { $0.type == "net.minecraft.util.datafix.fixes." + name }
        try check(found.count == 1 && found[0].part == 0, "\(name) is one step and the first of its version")
        return found[0].version
    }
    let ownFormat = try version(of: "LegacyWorldBorderFix"), ticks = try version(of: "WorldBorderWarningTimeFix")
    try check(ownFormat < ticks, "a border got its own format before its warning time was in ticks")

    // The movement time stays the same number through both steps, although it changed from milliseconds to ticks.
    let level: SavedTag = ["BorderSizeLerpTime": .long(12_345), "BorderWarningTime": .double(7.9), "BorderWarningBlocks": .double(9.9)]
    let border = try game.upgrade(level, as: "LEVEL", from: ownFormat - 1, to: ownFormat)["world_border"]
    try check(border["lerp_time"].number == 12_345, "LegacyWorldBorderFix keeps the movement time")
    try check(border["warning_time"] == .int(7) && border["warning_blocks"] == .int(9), "LegacyWorldBorderFix cuts warnings to whole numbers")

    func upgraded(warningTime: Int32, from: Int, to: Int) throws -> Int {
        let saved: SavedTag = ["data": ["warning_time": .int(warningTime), "lerp_time": .long(12_345)]]
        let data = try game.upgrade(saved, as: "SAVED_DATA_WORLD_BORDER", from: from, to: to)["data"]
        try check(data["lerp_time"].number == 12_345, "the movement time stays the same from \(from) to \(to)")
        return try data["warning_time"].int
    }
    let perSecond = try upgraded(warningTime: 1, from: ticks - 1, to: ticks)
    try check(perSecond > 1 && upgraded(warningTime: 7, from: ticks - 1, to: ticks) == 7 * perSecond, "a warning's seconds become ticks")
    try check(upgraded(warningTime: 7, from: ticks, to: currentVersion) == 7, "a warning's ticks stay ticks")

    let divisors = try sharedCenterDivisors(asking: game)
    try check(divisors[0] == 1 && divisors[1] > 1 && divisors[2] == 1, "only the second border's center is divided")
    return [
        "defaultBorderDamage": try initial("damagePerBlock"),
        "defaultBorderSafeZone": try initial("safeZone"),
        "defaultBorderWarningBlocks": try initial("warningBlocks"),
        "defaultBorderWarningTime": try initial("warningTime"),
        "borderWarningTicksVersion": .int(ticks),
        "borderWarningTicksPerSecond": .int(perSecond),
        "sharedBorderNetherDivisor": .decimal(divisors[1]),
    ]
}

/// What the game divides both coordinates of the shared border's center by, for the three files it makes from that border.
///
/// Followed from the call for each file to the division itself. What isn't checked is that the files are the Overworld's, the
/// Nether's and the End's in that order. That was read from `makeFixer` in 26.4 and has to be read again for each release.
func sharedCenterDivisors(asking game: Minecraft) throws -> [Double] {
    let fix = "net.minecraft.util.filefix.fixes.LevelDatToSavedDataFileFix"
    let file = "Lnet/minecraft/util/filefix/access/FileAccess;", tag = "Lcom/mojang/serialization/Dynamic;"
    let writeAll = Method(fix, "extractWorldBorderToFiles", "(\(file)\(file)\(file)\(tag))\(tag)")
    let writeOne = Method(fix, "extractWorldBorderToFile", "(\(file)\(tag)D)V")

    // writeOne(file, level, divisor), for each of the three files.
    let all = try game.code(of: writeAll)
    let divisors = try (0..<3).map { index in
        let call = Array(all.dropFirst(index * 4).prefix(4))
        guard call.count == 4, call[0].loads(index, "ALOAD"), call[1].loads(3, "ALOAD"), let divisor = call[2].double, call[3].method == writeOne else {
            throw changed("each border file is written with a divisor of its own")
        }
        return divisor
    }
    try check(all.count { $0.method == writeOne } == 3, "each border file is written once")

    // In it, level.update("center_x", function made from a method and the divisor), and the same for center_z.
    let one = try game.code(of: writeOne)
    let update = Method("com.mojang.serialization.Dynamic", "update", "(Ljava/lang/String;Ljava/util/function/Function;)\(tag)")
    for coordinate in ["center_x", "center_z"] {
        let starts = one.indices.filter { one[$0].constant == .string(coordinate) }
        let call = Array(one.dropFirst(starts.first ?? one.count).prefix(4))
        guard starts.count == 1, call.count == 4, call[1].loads(2, "DLOAD"), call[2].name == "INVOKEDYNAMIC", let division = call[2].method,
              division.type == fix, division.descriptor == "(D\(tag))\(tag)", call[3].method == update else {
            throw changed("\(coordinate) is replaced by a function of the divisor")
        }
        // That method: old.createDouble(old.asDouble(0) / divisor).
        let code = try game.code(of: division)
        try check(code.count == 8 && code[0].loads(2, "ALOAD") && code[1].loads(2, "ALOAD") && code[2].double == 0
                    && code[3].method == Method("com.mojang.serialization.Dynamic", "asDouble", "(D)D")
                    && code[4].loads(0, "DLOAD") && code[5].name == "DDIV"
                    && code[6].method == Method("com.mojang.serialization.Dynamic", "createDouble", "(D)\(tag)") && code[7].name == "ARETURN",
                  "\(coordinate) is divided by the divisor")
    }
    return divisors
}

private extension Instruction {
    func loads(_ variable: Int, _ kind: String) -> Bool {
        name.hasPrefix(kind) && self.variable == variable
    }

    var double: Double? {
        guard constantType == "double", case .decimal(let number)? = constant else { return nil }
        return number
    }
}

private func check(_ holds: Bool, _ expectation: String) throws {
    guard holds else { throw changed(expectation) }
}

private func changed(_ expectation: String) -> ToolError {
    ToolError("The game's border code changed. It was so that \(expectation). Read it before going on.")
}
