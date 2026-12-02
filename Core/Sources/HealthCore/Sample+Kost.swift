import Foundation

extension Sample {
    /// Invented diary for the picture and the tests: Erik writes meals, has a plan and a diet; Maria has a few meals.
    static func addKost(to d: inout AppData, today: String = Day.today) {
        let ago = { (n: Int) in Day.adding(today, days: -n) ?? today }
        d.foodPlans += [
            FoodPlan(id: "plan_erik_1", meta: meta(erik), validFrom: ago(200), lines: ["Tre måltider om dagen", "Inget socker och inga sötade drycker", "Ingen kvällsmat efter 20"]),
            FoodPlan(id: "plan_erik_2", meta: meta(erik), validFrom: ago(30), lines: ["Tre måltider om dagen", "Inget socker och inga sötade drycker", "Frukt är okej till frukost"]),
        ]
        d.diets += [DietPlan(id: "diet_erik", meta: meta(erik), name: "Lågfodmap", statedBy: "dietist", fromDay: ago(60), rules: "Tre veckors uteslutning, sedan återinförande en grupp i taget")]
        func meal(_ id: String, _ n: Int, _ time: String, _ kind: String, _ text: String, plan: String = "", sym: [String] = [], who: String = erik, file: String = "") -> MealNote {
            MealNote(id: id, meta: meta(who), day: ago(n), time: time, kind: kind, text: text, plan: plan, symptoms: sym, file: file)
        }
        d.meals += [
            meal("meal_e1", 0, "08:00", "frukost", "Gröt med blåbär", plan: "ja"),
            meal("meal_e2", 0, "12:30", "lunch", "Fisk, potatis och sallad", plan: "ja", file: "sample/plate-a.jpg"),
            meal("meal_e3", 1, "19:00", "middag", "Pasta med köttfärssås", plan: "ja", sym: ["uppsvald"]),
            meal("meal_e4", 1, "21:30", "mellanmal", "Två kakor", plan: "nej", sym: ["sug", "trott"]),
            meal("meal_e5", 2, "08:15", "frukost", "Ägg och rågbröd", plan: "ja", sym: ["mar_bra"]),
            meal("meal_e6", 4, "13:00", "lunch", "Soppa och bröd", sym: ["mage"]),
            meal("meal_m1", 0, "09:00", "frukost", "Yoghurt och müsli", who: maria),
            meal("meal_m2", 1, "18:30", "middag", "Grytan från igår", who: maria),
        ]
    }
}
