// The themes made puzzles take their names from. Data only. The order of
// `all`, and of every list inside a theme, is part of what a seed means:
// changing any of it changes the puzzle a seed gives. Names are common
// first names and everyday things, never real people or brands.

import Foundation

/// The built-in themes.
enum ThemeBank {
    /// Every theme. The order is part of the seed contract; add new themes at the end.
    static let all: [PuzzleTheme] = [bakeSale, petShow, campingTrip, library, gardenPlots, schoolFair]

    /// The theme with this id, if there is one.
    static func theme(id: String) -> PuzzleTheme? {
        all.first { $0.id == id }
    }

    /// The phrases of a lead category, whose items are people's first names.
    static let leadPhrases = CategoryPhrases(subject: "{item}", positive: "is {item}",
                                             negative: "is not {item}", either: "is {a} or {b}")

    static let bakeSale = PuzzleTheme(
        id: "bake-sale",
        titles: ["The Bake Sale", "Village Bake Sale", "Saturday Bake Sale"],
        entityPlural: "people",
        lead: ThemeCategory(
            name: "Baker",
            items: ["Ada", "Ben", "Cora", "Dev", "Elsa", "Finn", "Gia", "Hugo", "Ines", "Jude"],
            lowercasedInClues: false, phrases: leadPhrases),
        others: [
            ThemeCategory(
                name: "Bake",
                items: ["Apple pie", "Banana bread", "Brownies", "Cupcakes", "Flapjacks",
                        "Gingerbread", "Lemon tart", "Muffins", "Scones", "Shortbread"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who baked the {item}",
                                         positive: "baked the {item}",
                                         negative: "did not bake the {item}",
                                         either: "baked the {a} or the {b}")),
            ThemeCategory(
                name: "Tablecloth",
                items: ["Blue", "Green", "Grey", "Orange", "Pink", "Purple", "Red",
                        "Striped", "White", "Yellow"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person with the {item} tablecloth",
                                         positive: "had the {item} tablecloth",
                                         negative: "did not have the {item} tablecloth",
                                         either: "had the {a} or the {b} tablecloth")),
            ThemeCategory(
                name: "Drink",
                items: ["Apple juice", "Cocoa", "Coffee", "Ginger beer", "Iced tea",
                        "Lemonade", "Milk", "Tea", "Water"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who brought the {item}",
                                         positive: "brought the {item}",
                                         negative: "did not bring the {item}",
                                         either: "brought the {a} or the {b}")),
            ThemeCategory(
                name: "Came by",
                items: ["Bike", "Bus", "Car", "Ferry", "Scooter", "Taxi", "Train", "Tram", "Van"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who came by {item}",
                                         positive: "came by {item}",
                                         negative: "did not come by {item}",
                                         either: "came by {a} or {b}"))
        ],
        ordered: [
            OrderedThemeCategory(
                name: "Arrived",
                scale: OrderedScale(kind: .clock, starts: [7, 8, 9, 10], steps: [1], unit: ("hour", "hours")),
                phrases: CategoryPhrases(subject: "the person who arrived at {item}",
                                         positive: "arrived at {item}",
                                         negative: "did not arrive at {item}",
                                         either: "arrived at {a} or {b}"),
                comparisons: ComparisonPhrases(
                    lower: "{a} arrived earlier than {b}",
                    higher: "{a} arrived later than {b}",
                    exactlyHigher: "{a} arrived exactly {gap} after {b}",
                    exactlyLower: "{a} arrived exactly {gap} before {b}",
                    apart: "{a} and {b} arrived exactly {gap} apart")),
            OrderedThemeCategory(
                name: "Takings",
                scale: OrderedScale(kind: .number(prefix: "$", suffix: ""),
                                    starts: [10, 20, 30], steps: [5, 10], unit: nil),
                phrases: CategoryPhrases(subject: "the person who made {item}",
                                         positive: "made {item}",
                                         negative: "did not make {item}",
                                         either: "made {a} or {b}"),
                comparisons: ComparisonPhrases(
                    lower: "{a} made less money than {b}",
                    higher: "{a} made more money than {b}",
                    exactlyHigher: "{a} made exactly {gap} more than {b}",
                    exactlyLower: "{a} made exactly {gap} less than {b}",
                    apart: "Of {a} and {b}, one made exactly {gap} more than the other"))
        ])

    static let petShow = PuzzleTheme(
        id: "pet-show",
        titles: ["The Pet Show", "Village Pet Show", "Pet Show Prizes"],
        entityPlural: "people",
        lead: ThemeCategory(
            name: "Owner",
            items: ["Abby", "Blake", "Cleo", "Dan", "Esme", "Felix", "Greta", "Hal", "Isla", "Jon"],
            lowercasedInClues: false, phrases: leadPhrases),
        others: [
            ThemeCategory(
                name: "Pet",
                items: ["Budgie", "Cat", "Dog", "Ferret", "Goldfish", "Hamster", "Lizard",
                        "Parrot", "Rabbit", "Tortoise"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who brought the {item}",
                                         positive: "brought the {item}",
                                         negative: "did not bring the {item}",
                                         either: "brought the {a} or the {b}")),
            ThemeCategory(
                name: "Pet's name",
                items: ["Biscuit", "Clover", "Dot", "Fudge", "Pepper", "Pickle", "Smudge",
                        "Toffee", "Waffle", "Ziggy"],
                lowercasedInClues: false,
                phrases: CategoryPhrases(subject: "the person whose pet is called {item}",
                                         positive: "has a pet called {item}",
                                         negative: "does not have a pet called {item}",
                                         either: "has a pet called {a} or {b}")),
            ThemeCategory(
                name: "Ribbon",
                items: ["Blue", "Gold", "Green", "Orange", "Pink", "Purple", "Red", "Silver",
                        "White", "Yellow"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who won the {item} ribbon",
                                         positive: "won the {item} ribbon",
                                         negative: "did not win the {item} ribbon",
                                         either: "won the {a} or the {b} ribbon")),
            ThemeCategory(
                name: "Pet's habit",
                items: ["Begging", "Digging", "Exploring", "Hiding", "Napping", "Nibbling",
                        "Staring", "Stretching", "Yawning"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person whose pet's habit is {item}",
                                         positive: "listed {item} as their pet's habit",
                                         negative: "did not list {item} as their pet's habit",
                                         either: "listed {a} or {b} as their pet's habit")),
            ThemeCategory(
                name: "Treat",
                items: ["Apple slices", "Carrot sticks", "Cheese", "Cucumber", "Lettuce",
                        "Oat biscuits", "Peas", "Seeds", "Toast"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who packed the {item}",
                                         positive: "packed the {item}",
                                         negative: "did not pack the {item}",
                                         either: "packed the {a} or the {b}"))
        ],
        ordered: [
            OrderedThemeCategory(
                name: "Judged at",
                scale: OrderedScale(kind: .clock, starts: [9, 10, 11, 12], steps: [1], unit: ("hour", "hours")),
                phrases: CategoryPhrases(subject: "the person whose pet was judged at {item}",
                                         positive: "had their pet judged at {item}",
                                         negative: "did not have their pet judged at {item}",
                                         either: "had their pet judged at {a} or {b}"),
                comparisons: ComparisonPhrases(
                    lower: "{a} had their pet judged earlier than {b} did",
                    higher: "{a} had their pet judged later than {b} did",
                    exactlyHigher: "{a} had their pet judged exactly {gap} after {b} did",
                    exactlyLower: "{a} had their pet judged exactly {gap} before {b} did",
                    apart: "{a} and {b} had their pets judged exactly {gap} apart")),
            OrderedThemeCategory(
                name: "Score",
                scale: OrderedScale(kind: .number(prefix: "", suffix: " points"),
                                    starts: [10, 20, 30], steps: [5, 10], unit: ("point", "points")),
                phrases: CategoryPhrases(subject: "the person who scored {item}",
                                         positive: "scored {item}",
                                         negative: "did not score {item}",
                                         either: "scored {a} or {b}"),
                comparisons: ComparisonPhrases(
                    lower: "{a} scored lower than {b}",
                    higher: "{a} scored higher than {b}",
                    exactlyHigher: "{a} scored exactly {gap} more than {b}",
                    exactlyLower: "{a} scored exactly {gap} fewer than {b}",
                    apart: "Of {a} and {b}, one scored exactly {gap} more than the other"))
        ])
}
