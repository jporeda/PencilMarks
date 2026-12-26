// More themes for made puzzles: the garden plots and the school fair.
// Data only; see ThemeBank for what must not be reordered.

import Foundation

extension ThemeBank {
    static let gardenPlots = PuzzleTheme(
        id: "garden-plots",
        titles: ["The Garden Plots", "Community Garden", "Spring Planting"],
        entityPlural: "people",
        lead: ThemeCategory(
            name: "Gardener",
            items: ["Ansel", "Bella", "Cyrus", "Dina", "Enzo", "Freya", "Glen", "Hetty", "Ike", "Jada"],
            lowercasedInClues: false, phrases: leadPhrases),
        others: [
            ThemeCategory(
                name: "Vegetable",
                items: ["Beans", "Beetroot", "Carrots", "Leeks", "Lettuce", "Onions", "Peas",
                        "Potatoes", "Pumpkins", "Radishes"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who grew {item}",
                                         positive: "grew {item}",
                                         negative: "did not grow {item}",
                                         either: "grew {a} or {b}")),
            ThemeCategory(
                name: "Flower",
                items: ["Daisies", "Lavender", "Lilies", "Marigolds", "Pansies", "Poppies", "Roses",
                        "Sunflowers", "Tulips"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who planted {item}",
                                         positive: "planted {item}",
                                         negative: "did not plant {item}",
                                         either: "planted {a} or {b}")),
            ThemeCategory(
                name: "Tool",
                items: ["Fork", "Hoe", "Rake", "Shears", "Spade", "Trowel", "Watering can", "Wheelbarrow"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who borrowed the {item}",
                                         positive: "borrowed the {item}",
                                         negative: "did not borrow the {item}",
                                         either: "borrowed the {a} or the {b}")),
            ThemeCategory(
                name: "Visitor",
                items: ["Bee", "Blackbird", "Butterfly", "Frog", "Hedgehog", "Ladybird", "Sparrow",
                        "Snail", "Worm"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who found the {item}",
                                         positive: "found the {item}",
                                         negative: "did not find the {item}",
                                         either: "found the {a} or the {b}")),
            ThemeCategory(
                name: "Shed",
                items: ["Blue", "Brown", "Cream", "Green", "Grey", "Red", "White", "Yellow"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person with the {item} shed",
                                         positive: "had the {item} shed",
                                         negative: "did not have the {item} shed",
                                         either: "had the {a} or the {b} shed"))
        ],
        ordered: [
            OrderedThemeCategory(
                name: "Started at",
                scale: OrderedScale(kind: .clock, starts: [6, 7, 8], steps: [1], unit: ("hour", "hours")),
                phrases: CategoryPhrases(subject: "the person who started digging at {item}",
                                         positive: "started digging at {item}",
                                         negative: "did not start digging at {item}",
                                         either: "started digging at {a} or {b}"),
                comparisons: ComparisonPhrases(
                    lower: "{a} started digging earlier than {b}",
                    higher: "{a} started digging later than {b}",
                    exactlyHigher: "{a} started digging exactly {gap} after {b}",
                    exactlyLower: "{a} started digging exactly {gap} before {b}",
                    apart: "{a} and {b} started digging exactly {gap} apart")),
            OrderedThemeCategory(
                name: "Rows dug",
                scale: OrderedScale(kind: .number(prefix: "", suffix: " rows"),
                                    starts: [2, 3, 4], steps: [1, 2], unit: ("row", "rows")),
                phrases: CategoryPhrases(subject: "the person who dug {item}",
                                         positive: "dug {item}",
                                         negative: "did not dig {item}",
                                         either: "dug {a} or {b}"),
                comparisons: ComparisonPhrases(
                    lower: "{a} dug fewer rows than {b}",
                    higher: "{a} dug more rows than {b}",
                    exactlyHigher: "{a} dug exactly {gap} more than {b}",
                    exactlyLower: "{a} dug exactly {gap} fewer than {b}",
                    apart: "Of {a} and {b}, one dug exactly {gap} more than the other"))
        ])

    static let schoolFair = PuzzleTheme(
        id: "school-fair",
        titles: ["The School Fair", "Summer School Fair", "Fair on the Field"],
        entityPlural: "people",
        lead: ThemeCategory(
            name: "Student",
            items: ["Arlo", "Bess", "Cal", "Demi", "Ezra", "Fran", "Gabe", "Hattie", "Ivan", "Jem"],
            lowercasedInClues: false, phrases: leadPhrases),
        others: [
            ThemeCategory(
                name: "Stall",
                items: ["Bean bag toss", "Book swap", "Cake walk", "Face painting", "Lucky dip",
                        "Plant sale", "Raffle", "Ring toss", "Toy swap"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who ran the {item}",
                                         positive: "ran the {item}",
                                         negative: "did not run the {item}",
                                         either: "ran the {a} or the {b}")),
            ThemeCategory(
                name: "Prize",
                items: ["Balloon", "Bookmark", "Kite", "Medal", "Jigsaw", "Sticker sheet",
                        "Teddy bear", "Whistle", "Yo-yo"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who won the {item}",
                                         positive: "won the {item}",
                                         negative: "did not win the {item}",
                                         either: "won the {a} or the {b}")),
            ThemeCategory(
                name: "Snack",
                items: ["Apple", "Banana", "Cheese roll", "Flapjack", "Popcorn", "Pretzel",
                        "Raisins", "Sandwich"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who ate the {item}",
                                         positive: "ate the {item}",
                                         negative: "did not eat the {item}",
                                         either: "ate the {a} or the {b}")),
            ThemeCategory(
                name: "Hat",
                items: ["Beanie", "Bobble hat", "Cap", "Cowboy hat", "Party hat", "Straw hat",
                        "Sun hat", "Top hat", "Visor"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who wore the {item}",
                                         positive: "wore the {item}",
                                         negative: "did not wear the {item}",
                                         either: "wore the {a} or the {b}")),
            ThemeCategory(
                name: "Badge",
                items: ["Blue", "Gold", "Green", "Orange", "Pink", "Purple", "Red", "Silver", "Yellow"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person with the {item} badge",
                                         positive: "had the {item} badge",
                                         negative: "did not have the {item} badge",
                                         either: "had the {a} or the {b} badge"))
        ],
        ordered: [
            OrderedThemeCategory(
                name: "Raised",
                scale: OrderedScale(kind: .number(prefix: "$", suffix: ""),
                                    starts: [10, 15, 20], steps: [5, 10], unit: nil),
                phrases: CategoryPhrases(subject: "the person who raised {item}",
                                         positive: "raised {item}",
                                         negative: "did not raise {item}",
                                         either: "raised {a} or {b}"),
                comparisons: ComparisonPhrases(
                    lower: "{a} raised less money than {b}",
                    higher: "{a} raised more money than {b}",
                    exactlyHigher: "{a} raised exactly {gap} more than {b}",
                    exactlyLower: "{a} raised exactly {gap} less than {b}",
                    apart: "Of {a} and {b}, one raised exactly {gap} more than the other")),
            OrderedThemeCategory(
                name: "Shift began",
                scale: OrderedScale(kind: .clock, starts: [9, 10, 11, 12], steps: [1], unit: ("hour", "hours")),
                phrases: CategoryPhrases(subject: "the person who started work at {item}",
                                         positive: "started work at {item}",
                                         negative: "did not start work at {item}",
                                         either: "started work at {a} or {b}"),
                comparisons: ComparisonPhrases(
                    lower: "{a} started work earlier than {b}",
                    higher: "{a} started work later than {b}",
                    exactlyHigher: "{a} started work exactly {gap} after {b}",
                    exactlyLower: "{a} started work exactly {gap} before {b}",
                    apart: "{a} and {b} started work exactly {gap} apart"))
        ])
}
