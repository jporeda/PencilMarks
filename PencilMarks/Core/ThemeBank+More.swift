// More themes for made puzzles: the camping trip and the library. Data
// only; see ThemeBank for what must not be reordered.

import Foundation

extension ThemeBank {
    static let campingTrip = PuzzleTheme(
        id: "camping-trip",
        titles: ["The Camping Trip", "Camp by the Lake", "Weekend Campers"],
        entityPlural: "people",
        lead: ThemeCategory(
            name: "Camper",
            items: ["Alma", "Bram", "Cass", "Dara", "Eli", "Faye", "Gus", "Hana", "Ivo", "Juno"],
            lowercasedInClues: false, phrases: leadPhrases),
        others: [
            ThemeCategory(
                name: "Tent",
                items: ["Blue", "Brown", "Green", "Grey", "Orange", "Red", "Silver", "Teal",
                        "White", "Yellow"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who slept in the {item} tent",
                                         positive: "slept in the {item} tent",
                                         negative: "did not sleep in the {item} tent",
                                         either: "slept in the {a} or the {b} tent")),
            ThemeCategory(
                name: "Supper",
                items: ["Baked beans", "Chilli", "Corn cobs", "Noodles", "Pasta", "Rice",
                        "Sausages", "Soup", "Stew"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who cooked the {item}",
                                         positive: "cooked the {item}",
                                         negative: "did not cook the {item}",
                                         either: "cooked the {a} or the {b}")),
            ThemeCategory(
                name: "Job",
                items: ["Carrying water", "Chopping wood", "Fishing", "Lighting the fire",
                        "Packing up", "Pitching tents", "Reading the map", "Washing up"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person whose job was {item}",
                                         positive: "had the job of {item}",
                                         negative: "did not have the job of {item}",
                                         either: "had the job of {a} or {b}")),
            ThemeCategory(
                name: "Spotted",
                items: ["Badger", "Bat", "Deer", "Fox", "Hedgehog", "Heron", "Owl", "Rabbit", "Squirrel"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who spotted the {item}",
                                         positive: "spotted the {item}",
                                         negative: "did not spot the {item}",
                                         either: "spotted the {a} or the {b}")),
            ThemeCategory(
                name: "Forgot",
                items: ["Blanket", "Cup", "Hat", "Pillow", "Raincoat", "Socks", "Spoon",
                        "Toothbrush", "Torch"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who forgot the {item}",
                                         positive: "forgot the {item}",
                                         negative: "did not forget the {item}",
                                         either: "forgot the {a} or the {b}"))
        ],
        ordered: [
            OrderedThemeCategory(
                name: "Woke at",
                scale: OrderedScale(kind: .clock, starts: [4, 5, 6], steps: [1], unit: ("hour", "hours")),
                phrases: CategoryPhrases(subject: "the person who woke at {item}",
                                         positive: "woke at {item}",
                                         negative: "did not wake at {item}",
                                         either: "woke at {a} or {b}"),
                comparisons: ComparisonPhrases(
                    lower: "{a} woke earlier than {b}",
                    higher: "{a} woke later than {b}",
                    exactlyHigher: "{a} woke exactly {gap} after {b}",
                    exactlyLower: "{a} woke exactly {gap} before {b}",
                    apart: "{a} and {b} woke exactly {gap} apart")),
            OrderedThemeCategory(
                name: "Hiked",
                scale: OrderedScale(kind: .number(prefix: "", suffix: " miles"),
                                    starts: [2, 3, 4], steps: [1, 2], unit: ("mile", "miles")),
                phrases: CategoryPhrases(subject: "the person who hiked {item}",
                                         positive: "hiked {item}",
                                         negative: "did not hike {item}",
                                         either: "hiked {a} or {b}"),
                comparisons: ComparisonPhrases(
                    lower: "{a} hiked a shorter distance than {b}",
                    higher: "{a} hiked a longer distance than {b}",
                    exactlyHigher: "{a} hiked exactly {gap} more than {b}",
                    exactlyLower: "{a} hiked exactly {gap} less than {b}",
                    apart: "Of {a} and {b}, one hiked exactly {gap} more than the other"))
        ])

    static let library = PuzzleTheme(
        id: "library",
        titles: ["At the Library", "Library Day", "The Reading Room"],
        entityPlural: "people",
        lead: ThemeCategory(
            name: "Reader",
            items: ["Anya", "Basil", "Corin", "Della", "Emil", "Flora", "Gil", "Hazel", "Idris", "Joss"],
            lowercasedInClues: false, phrases: leadPhrases),
        others: [
            ThemeCategory(
                name: "Book",
                items: ["Atlas", "Comic", "Cookbook", "Fairy tale", "Ghost story", "Joke book",
                        "Mystery", "Poetry book", "Travel guide"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who borrowed the {item}",
                                         positive: "borrowed the {item}",
                                         negative: "did not borrow the {item}",
                                         either: "borrowed the {a} or the {b}")),
            ThemeCategory(
                name: "Seat",
                items: ["Bottom step", "Beanbag", "Bench", "Cushion", "Wooden chair", "Rug", "Sofa",
                        "Stool", "Window seat"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who sat on the {item}",
                                         positive: "sat on the {item}",
                                         negative: "did not sit on the {item}",
                                         either: "sat on the {a} or the {b}")),
            ThemeCategory(
                name: "Bookmark",
                items: ["Feather", "Leaf", "Paper clip", "Photo", "Postcard", "Receipt", "Ribbon",
                        "String", "Train ticket"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who used the {item} as a bookmark",
                                         positive: "used the {item} as a bookmark",
                                         negative: "did not use the {item} as a bookmark",
                                         either: "used the {a} or the {b} as a bookmark")),
            ThemeCategory(
                name: "Section",
                items: ["Art", "Cooking", "History", "Music", "Nature", "Science", "Sport", "Travel"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person who browsed the {item} section",
                                         positive: "browsed the {item} section",
                                         negative: "did not browse the {item} section",
                                         either: "browsed the {a} or the {b} section")),
            ThemeCategory(
                name: "Library card",
                items: ["Blue", "Green", "Grey", "Orange", "Pink", "Purple", "Red", "White", "Yellow"],
                lowercasedInClues: true,
                phrases: CategoryPhrases(subject: "the person with the {item} library card",
                                         positive: "had the {item} library card",
                                         negative: "did not have the {item} library card",
                                         either: "had the {a} or the {b} library card"))
        ],
        ordered: [
            OrderedThemeCategory(
                name: "Arrived",
                scale: OrderedScale(kind: .clock, starts: [9, 10, 11], steps: [1], unit: ("hour", "hours")),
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
                name: "Pages read",
                scale: OrderedScale(kind: .number(prefix: "", suffix: " pages"),
                                    starts: [10, 20, 30], steps: [5, 10], unit: ("page", "pages")),
                phrases: CategoryPhrases(subject: "the person who read {item}",
                                         positive: "read {item}",
                                         negative: "did not read {item}",
                                         either: "read {a} or {b}"),
                comparisons: ComparisonPhrases(
                    lower: "{a} read fewer pages than {b}",
                    higher: "{a} read more pages than {b}",
                    exactlyHigher: "{a} read exactly {gap} more than {b}",
                    exactlyLower: "{a} read exactly {gap} fewer than {b}",
                    apart: "Of {a} and {b}, one read exactly {gap} more than the other"))
        ])
}
