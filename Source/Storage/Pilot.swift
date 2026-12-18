import Foundation

public struct Prompt: Sendable {
    public let front, back, question: String
    public let choices: [String]
    public let answer: Int
    public let why: String

    init(_ front: String, _ back: String, _ question: String, _ choices: [String], _ answer: Int, _ why: String) {
        self.front = front
        self.back = back
        self.question = question
        self.choices = choices
        self.answer = answer
        self.why = why
    }
}

public let lesson = """
Imagine a cup and a bucket of water, both at 40 °C. A thermometer gives the same reading in each. Temperature tells us about the average energy of particle motion.

The bucket contains many more water molecules. At the same temperature, the larger amount of water has more total thermal energy.

Now put a cool spoon into the warm cup. Energy flows from the water to the spoon. We call energy transferred because of a temperature difference heat. When both reach the same temperature, the net transfer stops.
"""

public let deck = [
    Prompt("What does a thermometer measure?", "Temperature, a measure related to average particle motion.",
           "A cup and a bucket of water are both at 40 °C. Which has a higher temperature?",
           ["The cup", "The bucket", "Neither"], 2, "Both read 40 °C. Having more water doesn’t make the bucket hotter."),
    Prompt("What is heat?", "Energy transferred because of a temperature difference.",
           "A cool spoon sits in warm soup. Which way does heat flow?",
           ["Soup to spoon", "Spoon to soup", "Neither way"], 0, "The soup is warmer, so it transfers energy to the spoon."),
    Prompt("Does the amount of water matter?", "Yes. At the same temperature, more water has more thermal energy.",
           "Two bottles of water are at 20 °C. Which holds more thermal energy?",
           ["The 250 mL bottle", "The 1 L bottle", "They’re equal"], 1, "One liter is 1,000 mL, so it contains four times as much water at the same temperature."),
    Prompt("What is thermal equilibrium?", "Equal temperatures with no net heat flow.",
           "Two touching blocks have reached the same temperature. What happens next?",
           ["Net heat flow stops", "Both heat up", "The larger block gets hotter"], 0, "Without a temperature difference there is no net heat flow."),
    Prompt("What happens to particle motion when water warms?", "While water stays liquid, its particles move faster on average.",
           "Water warms from 10 °C to 30 °C. How does average molecular motion change?",
           ["It slows", "It speeds up", "It stops"], 1, "Higher temperature means more average kinetic energy."),
    Prompt("What is a temperature change?", "Subtract the starting temperature from the final temperature.",
           "A drink warms from 8 °C to 21 °C. How much did it warm?",
           ["29 °C", "21 °C", "13 °C"], 2, "Subtract the starting value from the final value. 21 − 8 = 13 °C.")
]

public struct Study: Sendable {
    public var day = ""
    public var completed = false
    public var cards: [Int] = []
    public var problems: [Int] = []
    public var responses: [Int: [Int]] = [:]
    public var mistakes: [Int] = []
    public var correct = 0
    public var total = 0
    public init() {}
}

public enum Action: Sendable {
    case load, finish, reset, rate(Int, Int), answer(Int, Int, Int)
}
