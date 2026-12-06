package hu.dncs.tracker.household.application.suggest;

import java.util.Set;

/** The answers from the guided "create with help" flow. Every value is chosen from a fixed list, except notes. */
public record HouseholdSuggestionQuery(Situation situation, int peopleCount, Set<KidAge> kids, Set<Pet> pets,
                                       Home home, Set<Focus> focus, String notes, String language) {
    public enum Situation { FAMILY, COUPLE, ROOMMATES, STUDENTS, SOLO, OTHER }
    public enum KidAge { TODDLERS, SCHOOL_AGE, TEENS }
    public enum Pet { DOG, CAT, SMALL_ANIMAL, BIRD, FISH, REPTILE }
    public enum Home { APARTMENT, HOUSE, HOUSE_WITH_GARDEN, DORM }
    public enum Focus { CLEANING, KITCHEN, LAUNDRY, GROCERIES, BILLS, PLANTS, FAIR_SHARING, KIDS_RESPONSIBILITY }
}
