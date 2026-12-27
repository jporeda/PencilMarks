// The symbols an item's icon can be, in the order they are offered, with
// the words in a name that suggest each one.

import Foundation

/// One symbol on offer.
struct ItemIconChoice: Hashable, Sendable {
    /// The SF Symbols name.
    let symbol: String
    /// What it shows, read by VoiceOver.
    let name: String
    /// Lowercase words that suggest it. A plural made with "s" also counts.
    let words: [String]

    init(_ symbol: String, _ name: String, _ words: String) {
        self.symbol = symbol
        self.name = name
        self.words = words.split(separator: " ").map(String.init)
    }
}

/// Symbols of one kind, offered together under a heading.
struct ItemIconGroup: Hashable, Sendable {
    let name: String
    let choices: [ItemIconChoice]
}

/// Every symbol on offer. Icons are saved by symbol name, so moving a
/// choice here never changes a saved one. A saved symbol that is not here
/// is drawn as the name's letter.
enum ItemIconBank {
    static let groups: [ItemIconGroup] = [
        ItemIconGroup(name: "Food", choices: [
            ItemIconChoice("cup.and.saucer.fill", "Cup", "coffee cup cafe cocoa teapot teacup"),
            ItemIconChoice("wineglass.fill", "Wine glass", "wine glass bar"),
            ItemIconChoice("fork.knife", "Fork and knife", "food dinner lunch restaurant meal"),
            ItemIconChoice("birthday.cake.fill", "Cake", "cake pie dessert baker bakery"),
            ItemIconChoice("carrot.fill", "Carrot", "carrot vegetable salad")
        ]),
        ItemIconGroup(name: "People", choices: [
            ItemIconChoice("person.fill", "Person", "person man woman guest friend neighbor neighbour"),
            ItemIconChoice("figure.walk", "Walker", "walker hiker visitor"),
            ItemIconChoice("crown.fill", "Crown", "king queen prince princess lord lady duke duchess crown"),
            ItemIconChoice("graduationcap.fill", "Graduation cap", "student teacher professor school graduate"),
            ItemIconChoice("stethoscope", "Stethoscope", "doctor nurse hospital"),
            ItemIconChoice("theatermasks.fill", "Masks", "actor actress theater theatre play drama")
        ]),
        ItemIconGroup(name: "Animals", choices: [
            ItemIconChoice("pawprint.fill", "Paw print", "pet animal paw bear fox wolf"),
            ItemIconChoice("dog.fill", "Dog", "dog puppy hound terrier poodle beagle"),
            ItemIconChoice("cat.fill", "Cat", "cat kitten tabby"),
            ItemIconChoice("bird.fill", "Bird", "bird parrot robin owl duck crow canary"),
            ItemIconChoice("fish.fill", "Fish", "fish goldfish trout salmon shark"),
            ItemIconChoice("lizard.fill", "Lizard", "lizard gecko dragon iguana"),
            ItemIconChoice("tortoise.fill", "Tortoise", "tortoise turtle"),
            ItemIconChoice("hare.fill", "Hare", "hare rabbit bunny"),
            ItemIconChoice("ant.fill", "Ant", "ant insect bug"),
            ItemIconChoice("ladybug.fill", "Ladybug", "ladybug beetle ladybird")
        ]),
        ItemIconGroup(name: "Places", choices: [
            ItemIconChoice("house.fill", "House", "house home cottage cabin manor villa barn"),
            ItemIconChoice("building.2.fill", "Buildings", "city town office tower hotel apartment"),
            ItemIconChoice("building.columns.fill", "Columns", "bank museum court library"),
            ItemIconChoice("tent.fill", "Tent", "tent camp camping"),
            ItemIconChoice("bed.double.fill", "Bed", "bed bedroom"),
            ItemIconChoice("sofa.fill", "Sofa", "sofa couch lounge parlor parlour"),
            ItemIconChoice("bathtub.fill", "Bathtub", "bath bathroom bathtub"),
            ItemIconChoice("door.left.hand.closed", "Door", "door hall cellar attic closet"),
            ItemIconChoice("stove.fill", "Stove", "stove kitchen oven cook chef"),
            ItemIconChoice("lamp.desk.fill", "Lamp", "lamp light study lantern"),
            ItemIconChoice("chair.fill", "Chair", "chair seat")
        ]),
        ItemIconGroup(name: "Nature", choices: [
            ItemIconChoice("leaf.fill", "Leaf", "leaf plant herb tea garden mint"),
            ItemIconChoice("tree.fill", "Tree", "tree oak pine forest park wood maple"),
            ItemIconChoice("camera.macro", "Flower", "flower rose tulip lily daisy violet"),
            ItemIconChoice("sun.max.fill", "Sun", "sun summer morning sunday sunny"),
            ItemIconChoice("moon.fill", "Moon", "moon night evening"),
            ItemIconChoice("star.fill", "Star", "star"),
            ItemIconChoice("cloud.fill", "Cloud", "cloud sky"),
            ItemIconChoice("snowflake", "Snowflake", "snow winter ice frost"),
            ItemIconChoice("flame.fill", "Flame", "fire flame candle"),
            ItemIconChoice("drop.fill", "Drop", "water rain drop oil"),
            ItemIconChoice("bolt.fill", "Lightning bolt", "lightning thunder storm electric"),
            ItemIconChoice("mountain.2.fill", "Mountains", "mountain hill peak valley")
        ]),
        ItemIconGroup(name: "Travel", choices: [
            ItemIconChoice("beach.umbrella.fill", "Beach umbrella", "beach island coast holiday vacation"),
            ItemIconChoice("globe.americas.fill", "Globe", "world country globe earth"),
            ItemIconChoice("map.fill", "Map", "map compass"),
            ItemIconChoice("flag.fill", "Flag", "flag"),
            ItemIconChoice("bicycle", "Bicycle", "bicycle bike cyclist"),
            ItemIconChoice("car.fill", "Car", "car taxi driver"),
            ItemIconChoice("bus.fill", "Bus", "bus coach"),
            ItemIconChoice("tram.fill", "Train", "train tram railway station"),
            ItemIconChoice("airplane", "Airplane", "airplane plane pilot airport flight"),
            ItemIconChoice("sailboat.fill", "Sailboat", "boat ship sailor sail yacht"),
            ItemIconChoice("fuelpump.fill", "Fuel pump", "gas petrol fuel")
        ]),
        ItemIconGroup(name: "Things", choices: [
            ItemIconChoice("key.fill", "Key", "key"),
            ItemIconChoice("lock.fill", "Lock", "lock safe vault"),
            ItemIconChoice("bell.fill", "Bell", "bell"),
            ItemIconChoice("gift.fill", "Gift", "gift present birthday"),
            ItemIconChoice("book.fill", "Book", "book novel diary"),
            ItemIconChoice("envelope.fill", "Envelope", "letter mail envelope"),
            ItemIconChoice("newspaper.fill", "Newspaper", "newspaper news"),
            ItemIconChoice("pencil", "Pencil", "pencil pen writer author"),
            ItemIconChoice("paintbrush.fill", "Paintbrush", "paint painter artist brush painting"),
            ItemIconChoice("camera.fill", "Camera", "camera photo photographer"),
            ItemIconChoice("music.note", "Music note", "music song singer"),
            ItemIconChoice("guitars.fill", "Guitar", "guitar guitarist band"),
            ItemIconChoice("pianokeys", "Piano", "piano pianist"),
            ItemIconChoice("film", "Film", "film movie"),
            ItemIconChoice("gamecontroller.fill", "Game controller", "game gamer"),
            ItemIconChoice("puzzlepiece.fill", "Puzzle piece", "puzzle toy"),
            ItemIconChoice("dice.fill", "Dice", "dice"),
            ItemIconChoice("trophy.fill", "Trophy", "trophy prize winner"),
            ItemIconChoice("medal.fill", "Medal", "medal"),
            ItemIconChoice("soccerball", "Soccer ball", "soccer football"),
            ItemIconChoice("basketball.fill", "Basketball", "basketball"),
            ItemIconChoice("tennis.racket", "Tennis racket", "tennis"),
            ItemIconChoice("bag.fill", "Bag", "bag purse shop store"),
            ItemIconChoice("cart.fill", "Cart", "cart grocery market"),
            ItemIconChoice("tshirt.fill", "Shirt", "shirt clothes jacket coat"),
            ItemIconChoice("shoe.fill", "Shoe", "shoe boot sneaker"),
            ItemIconChoice("hat.widebrim.fill", "Hat", "hat cap"),
            ItemIconChoice("eyeglasses", "Eyeglasses", "glasses eyeglasses spectacles"),
            ItemIconChoice("umbrella.fill", "Umbrella", "umbrella"),
            ItemIconChoice("hammer.fill", "Hammer", "hammer builder carpenter"),
            ItemIconChoice("wrench.and.screwdriver.fill", "Tools", "wrench tool mechanic plumber"),
            ItemIconChoice("scissors", "Scissors", "scissors barber tailor"),
            ItemIconChoice("magnifyingglass", "Magnifying glass", "detective clue magnifier inspector"),
            ItemIconChoice("clock.fill", "Clock", "clock time watch hour"),
            ItemIconChoice("calendar", "Calendar", "calendar monday tuesday wednesday thursday friday saturday"),
            ItemIconChoice("dollarsign.circle.fill", "Money", "money coin cash dollar"),
            ItemIconChoice("diamond.fill", "Diamond", "diamond jewel ring gem necklace"),
            ItemIconChoice("heart.fill", "Heart", "heart love wedding")
        ])
    ]

    static let all: [ItemIconChoice] = groups.flatMap(\.choices)

    /// What a symbol shows, in words, or nil for one not on offer.
    static func name(of symbol: String) -> String? { namesBySymbol[symbol] }

    private static let namesBySymbol = Dictionary(all.map { ($0.symbol, $0.name) }, uniquingKeysWith: { first, _ in first })

    /// The symbols a name's words suggest.
    static func matches(for name: String) -> [ItemIconChoice] {
        let words = Set(ItemIcon.words(in: name))
        return all.filter { choice in choice.words.contains { words.contains($0) || words.contains($0 + "s") } }
    }

    /// The symbols to offer first for an item: those its name suggests, then
    /// the first few of the group its category is named after.
    static func suggestions(for name: String, inCategory category: String) -> [ItemIconChoice] {
        let ofCategory = groups.first { $0.name.nameKey == category.nameKey }?.choices.prefix(3) ?? []
        let ofName = matches(for: name)
        return ofName + ofCategory.filter { !ofName.contains($0) }
    }

    /// The symbols found by typing part of what they show or of a word that suggests them.
    static func search(_ text: String) -> [ItemIconChoice] {
        let key = text.nameKey
        guard !key.isEmpty else { return all }
        return all.filter { choice in
            choice.name.nameKey.hasPrefix(key) || choice.words.contains { $0.hasPrefix(key) || $0 + "s" == key }
        }
    }
}
