import Foundation

extension Sample {
    /// Invented sleep for the picture and the tests: Erik has a sleep problem with things tried, snoring notes, a CPAP and a sleep study.
    static func addSomn(to d: inout AppData, today: String = Day.today) {
        let ago = { (n: Int) in Day.adding(today, days: -n) ?? today }
        if let i = d.people.firstIndex(where: { $0.id == erik }) { d.people[i].sleepGoalMinutes = 420 }
        d.sleepProblems += [
            SleepProblem(id: "sleepp_erik_1", meta: meta(erik), kind: "natten", fromDay: ago(150), tried: [
                SleepAttempt(what: "Melatonin", day: ago(100), helped: "lite"), SleepAttempt(what: "Ingen skärm efter 21", day: ago(60), helped: "ja")], note: "Vaknar vid tre."),
            SleepProblem(id: "sleepp_maria_1", meta: meta(maria), kind: "somna", fromDay: ago(40)),
        ]
        d.snoreNotes += [
            SnoreNote(id: "snore_erik_1", meta: meta(erik), day: ago(12), kind: "snarkning", who: "annan", loud: "mycket", note: "Maria hörde det genom väggen."),
            SnoreNote(id: "snore_erik_2", meta: meta(erik), day: ago(5), kind: "uppehall", who: "annan"),
        ]
        d.sleepAids += [
            SleepAid(id: "sleepa_erik_1", meta: meta(erik), kind: "utredning", name: "Sömnregistrering hemma", fromDay: ago(45), toDay: ago(44), note: "Svar väntas."),
            SleepAid(id: "sleepa_erik_2", meta: meta(erik), kind: "bettskena", fromDay: ago(20), helped: "lite"),
        ]
    }

    /// Eight invented nights up to `today` (the picture and the tests use these; the real page reads Garmin).
    public static func nights(today: String = Day.today) -> [SleepNight] {
        let mins = [412, 385, 440, 298, 455, 402, 360, 430]
        return mins.enumerated().map { i, m in
            SleepNight(day: Day.adding(today, days: -i) ?? today, minutes: m, deep: m / 6, light: m / 2, rem: m / 4, awake: m / 14,
                       bed: "23:00", wake: "06:30", hrv: Double(48 + i % 4), resting: Double(55 + i % 3), batteryGain: 60 + i % 5, batteryMorning: 80 - i % 6,
                       stress: 28 + i % 7, spo2: 95, spo2Low: Double(88 + i % 4), breaths: 14)
        }
    }
}
