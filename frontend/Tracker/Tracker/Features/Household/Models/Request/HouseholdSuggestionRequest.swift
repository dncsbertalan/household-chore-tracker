import SwiftUI

/// The answers from the guided household setup. The assistant drafts a household from them.
nonisolated struct HouseholdSuggestionRequest: Encodable, Equatable, Sendable {
    var situation: Situation = .family
    var peopleCount = 3
    var kids: Set<KidAge> = []
    var pets: Set<Pet> = []
    var home: Home = .apartment
    var focus: Set<Focus> = []
    var notes = ""
    var language = "en"

    /// Kids only come up for households that may have them.
    var asksAboutKids: Bool { situation == .family || situation == .couple || situation == .other }

    /// What is sent: kids are dropped when the situation changed to one without them.
    var normalized: Self {
        var copy = self
        if !asksAboutKids { copy.kids = [] }
        copy.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        return copy
    }

    enum Situation: String, Encodable, CaseIterable, Identifiable, Sendable {
        case family = "FAMILY", couple = "COUPLE", roommates = "ROOMMATES", students = "STUDENTS", solo = "SOLO", other = "OTHER"
        var id: String { rawValue }
        /// A sensible head count to start from.
        var typicalPeopleCount: Int {
            switch self {
            case .family: 4
            case .couple: 2
            case .roommates, .students: 3
            case .solo: 1
            case .other: 2
            }
        }
    }

    enum KidAge: String, Encodable, CaseIterable, Identifiable, Sendable {
        case toddlers = "TODDLERS", schoolAge = "SCHOOL_AGE", teens = "TEENS"
        var id: String { rawValue }
    }

    enum Pet: String, Encodable, CaseIterable, Identifiable, Sendable {
        case dog = "DOG", cat = "CAT", smallAnimal = "SMALL_ANIMAL", bird = "BIRD", fish = "FISH", reptile = "REPTILE"
        var id: String { rawValue }
    }

    enum Home: String, Encodable, CaseIterable, Identifiable, Sendable {
        case apartment = "APARTMENT", house = "HOUSE", houseWithGarden = "HOUSE_WITH_GARDEN", dorm = "DORM"
        var id: String { rawValue }
    }

    enum Focus: String, Encodable, CaseIterable, Identifiable, Sendable {
        case cleaning = "CLEANING", kitchen = "KITCHEN", laundry = "LAUNDRY", groceries = "GROCERIES"
        case bills = "BILLS", plants = "PLANTS", fairSharing = "FAIR_SHARING", kidsResponsibility = "KIDS_RESPONSIBILITY"
        var id: String { rawValue }
    }

    enum CodingKeys: String, CodingKey { case situation, peopleCount, kids, pets, home, focus, notes, language }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(situation, forKey: .situation)
        try container.encode(peopleCount, forKey: .peopleCount)
        // Sorted, so a retry of the same answers sends the same body and reuses its idempotency receipt.
        try container.encode(kids.map(\.rawValue).sorted(), forKey: .kids)
        try container.encode(pets.map(\.rawValue).sorted(), forKey: .pets)
        try container.encode(home, forKey: .home)
        try container.encode(focus.map(\.rawValue).sorted(), forKey: .focus)
        try container.encodeIfPresent(notes.isEmpty ? nil : notes, forKey: .notes)
        try container.encode(language, forKey: .language)
    }
}

/// A picture, a title and a short description for each answer, shown on the option tiles.
protocol AssistanceOption: Identifiable, Hashable {
    var title: LocalizedStringKey { get }
    var detail: LocalizedStringKey? { get }
    var symbol: String { get }
    var tint: Color { get }
}

extension HouseholdSuggestionRequest.Situation: AssistanceOption {
    var title: LocalizedStringKey {
        switch self {
        case .family: "Family"
        case .couple: "Couple"
        case .roommates: "Roommates"
        case .students: "Students"
        case .solo: "Just me"
        case .other: "Something else"
        }
    }
    var detail: LocalizedStringKey? {
        switch self {
        case .family: "Parents, kids, grandparents"
        case .couple: "Two people sharing a home"
        case .roommates: "Friends or flatmates"
        case .students: "A dorm or a shared student flat"
        case .solo: "Keep my own chores on track"
        case .other: "Tell the assistant later"
        }
    }
    var symbol: String {
        switch self {
        case .family: "figure.2.and.child.holdinghands"
        case .couple: "heart.fill"
        case .roommates: "person.3.fill"
        case .students: "graduationcap.fill"
        case .solo: "person.fill"
        case .other: "sparkles"
        }
    }
    var tint: Color {
        switch self {
        case .family: .orange
        case .couple: .pink
        case .roommates: .teal
        case .students: .indigo
        case .solo: .blue
        case .other: .purple
        }
    }
}

extension HouseholdSuggestionRequest.KidAge: AssistanceOption {
    var title: LocalizedStringKey {
        switch self {
        case .toddlers: "Little ones"
        case .schoolAge: "School age"
        case .teens: "Teenagers"
        }
    }
    var detail: LocalizedStringKey? {
        switch self {
        case .toddlers: "Under 6"
        case .schoolAge: "6 to 12"
        case .teens: "13 and up"
        }
    }
    var symbol: String {
        switch self {
        case .toddlers: "teddybear.fill"
        case .schoolAge: "backpack.fill"
        case .teens: "headphones"
        }
    }
    var tint: Color {
        switch self {
        case .toddlers: .pink
        case .schoolAge: .orange
        case .teens: .purple
        }
    }
}

extension HouseholdSuggestionRequest.Pet: AssistanceOption {
    var title: LocalizedStringKey {
        switch self {
        case .dog: "Dog"
        case .cat: "Cat"
        case .smallAnimal: "Small animal"
        case .bird: "Bird"
        case .fish: "Fish"
        case .reptile: "Reptile"
        }
    }
    var detail: LocalizedStringKey? { nil }
    var symbol: String {
        switch self {
        case .dog: "dog.fill"
        case .cat: "cat.fill"
        case .smallAnimal: "hare.fill"
        case .bird: "bird.fill"
        case .fish: "fish.fill"
        case .reptile: "lizard.fill"
        }
    }
    var tint: Color {
        switch self {
        case .dog: .brown
        case .cat: .orange
        case .smallAnimal: .pink
        case .bird: .cyan
        case .fish: .blue
        case .reptile: .green
        }
    }
}

extension HouseholdSuggestionRequest.Home: AssistanceOption {
    var title: LocalizedStringKey {
        switch self {
        case .apartment: "Apartment"
        case .house: "House"
        case .houseWithGarden: "House with a garden"
        case .dorm: "Dorm room"
        }
    }
    var detail: LocalizedStringKey? { nil }
    var symbol: String {
        switch self {
        case .apartment: "building.2.fill"
        case .house: "house.fill"
        case .houseWithGarden: "tree.fill"
        case .dorm: "bed.double.fill"
        }
    }
    var tint: Color {
        switch self {
        case .apartment: .indigo
        case .house: .orange
        case .houseWithGarden: .green
        case .dorm: .purple
        }
    }
}

extension HouseholdSuggestionRequest.Focus: AssistanceOption {
    var title: LocalizedStringKey {
        switch self {
        case .cleaning: "Cleaning"
        case .kitchen: "Kitchen and dishes"
        case .laundry: "Laundry"
        case .groceries: "Groceries"
        case .bills: "Bills and admin"
        case .plants: "Plants"
        case .fairSharing: "Sharing fairly"
        case .kidsResponsibility: "Kids helping out"
        }
    }
    var detail: LocalizedStringKey? { nil }
    var symbol: String {
        switch self {
        case .cleaning: "bubbles.and.sparkles.fill"
        case .kitchen: "fork.knife"
        case .laundry: "washer.fill"
        case .groceries: "cart.fill"
        case .bills: "creditcard.fill"
        case .plants: "camera.macro"
        case .fairSharing: "scalemass.fill"
        case .kidsResponsibility: "star.fill"
        }
    }
    var tint: Color {
        switch self {
        case .cleaning: .cyan
        case .kitchen: .orange
        case .laundry: .blue
        case .groceries: .green
        case .bills: .indigo
        case .plants: .mint
        case .fairSharing: .purple
        case .kidsResponsibility: .yellow
        }
    }
}
