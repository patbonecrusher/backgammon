import BackgammonCore
import Foundation

/// Prepared positions opened with the `-demo <name>` launch argument, for screenshots and testing.
/// Add `-demoFrozen YES` to stop the computer from playing on.
enum Demo {
    /// A saved match in the format `GameModel` writes, or nil if there is no demo of that name.
    static func savedMatch(named name: String) -> Data? {
        // Lanes 0...23, bar, borne off, for the player and then the computer.
        let position: (white: [Int: Int], black: [Int: Int], phase: String, score: [Int], cube: String)
        switch name {
        case "midgame":
            position = ([5: 4, 7: 3, 3: 2, 12: 4, 20: 1, 23: 1], [5: 5, 7: 3, 12: 4, 4: 2, 23: 1],
                        #"{"moving":{"_0":0,"_1":4,"_2":2}}"#, [2, 3], #"{"value":2,"owner":0}"#)
        case "double":
            position = ([5: 4, 4: 3, 3: 2, 7: 3, 12: 2, 15: 1], [5: 4, 4: 3, 3: 3, 2: 2, 6: 3],
                        #"{"doubleOffered":{"by":1}}"#, [1, 2], #"{"value":1}"#)
        case "bearoff":
            position = ([5: 2, 4: 3, 2: 2, 1: 2, 0: 1], [4: 3, 3: 2, 2: 2, 1: 3, 0: 2],
                        #"{"moving":{"_0":0,"_1":6,"_2":5}}"#, [4, 3], #"{"value":2,"owner":1}"#)
        default:
            return nil
        }
        func lanes(_ placed: [Int: Int]) -> String {
            var lanes = [Int](repeating: 0, count: 26)
            for (lane, count) in placed { lanes[lane] = count }
            lanes[25] = 15 - lanes.reduce(0, +)
            return "[" + lanes.map(String.init).joined(separator: ",") + "]"
        }
        let json = """
        {"match":{"length":7,"cubeEnabled":true,"score":\(position.score),"isCrawford":false,"crawfordDone":false,
        "board":[\(lanes(position.white)),\(lanes(position.black))],"cube":\(position.cube),"phase":\(position.phase),"results":[]},
        "level":3,"recordedGames":0}
        """
        return Data(json.utf8)
    }
}
