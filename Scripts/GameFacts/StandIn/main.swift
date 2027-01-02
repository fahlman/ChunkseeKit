import Foundation
import ToolSupport

// Plays the program that asks Minecraft, for the tests of the conversation with it. It gives each question back as its
// answer. The argument names one way to misbehave, or none.

let behavior = CommandLine.arguments.dropFirst().first
FileHandle.standardError.write(Data("started\n".utf8))

func say(_ text: String) {
    FileHandle.standardOutput.write(Data(text.utf8))
}

while let line = readLine() {
    guard let question = try? JSON(parsing: Data(line.utf8)), let number = try? question["number"].int else { exit(5) }
    let answer = question.text(), good = "{\"number\":\(number),\"answer\":\(answer)}\n"
    switch behavior {
    // Bad replies
    case "problem": say("{\"number\":\(number),\"problem\":\"there is no such field\"}\n")
    case "ends early": exit(0)
    case "never answers": sleep(3)
    case "answers late":
        usleep(600_000)
        say(good)
    case "half a reply":
        say(String(good.dropLast(3)))
        exit(0)
    case "not JSON": say("ready\n")
    case "another number": say("{\"number\":\(number + 1),\"answer\":\(answer)}\n")
    case "number with a zero": say("{\"number\":0\(number),\"answer\":\(answer)}\n")
    case "number with a plus": say("{\"number\":+\(number),\"answer\":\(answer)}\n")
    case "bad number inside": say("{\"number\":\(number),\"answer\":{\"size\":[01.5]}}\n")
    case "too large inside": say("{\"number\":\(number),\"answer\":[1e999]}\n")
    case "both": say("{\"number\":\(number),\"answer\":\(answer),\"problem\":\"odd\"}\n")
    case "neither": say("{\"number\":\(number),\"reply\":\(answer)}\n")
    case "never stops talking": while true { say("xxxxxxxxxxxxxxxx") }
    // A good reply, and one too many
    case "twice": say(good + good)
    default: say(good)
    }
}
switch behavior {
// Bad ends
case "ends late": usleep(900_000)
case "never ends": sleep(3)
case "ends badly": exit(4)
case "one more line": say("goodbye\n")
default: break
}
