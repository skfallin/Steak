import Foundation
import SwiftData

@main
struct AnalysisChecks {
    @MainActor
    static func main() {
        let pasta = AnalysisIngredient(id: "i1", name: "Pasta", state: "cotta", grams: 200, kcalPer100g: 150, proteinPer100g: 5, carbsPer100g: 30, fatPer100g: 1, isManual: false)
        let olio = AnalysisIngredient(id: "i2", name: "Olio", state: "crudo", grams: 10, kcalPer100g: 884, proteinPer100g: 0, carbsPer100g: 0, fatPer100g: 100, isManual: false)
        let t = [pasta, olio].totals
        precondition(abs(t.kcal - 388.4) < 0.001 && abs(t.fat - 12) < 0.001 && t.grams == 210 && abs(t.carbs - 60) < 0.001)
        precondition([AnalysisIngredient]().totals == NutritionTotals(kcal: 0, protein: 0, carbs: 0, fat: 0, grams: 0))

        let entry = FoodEntry(name: "Pasta all'olio", calories: 0, protein: 0, carbs: 0, fat: 0, grams: 0, mealType: .lunch, origin: .photoAI)
        entry.applyTotals(t)
        precondition(abs(entry.calories - 388.4) < 0.001 && abs(entry.protein - 10) < 0.001 && abs(entry.carbs - 60) < 0.001 && abs(entry.fat - 12) < 0.001 && entry.grams == 210)
        precondition(entry.origin == .photoAI && entry.originRaw == "photoAI")
        precondition(FoodEntry(name: "Mela", calories: 52, protein: 0, carbs: 14, fat: 0, grams: 150, mealType: .snack).origin == nil)

        // Snapshot round trip: every stored DishAnalysis field survives delete (cascade) and makeEntry, as in undo.
        let container = try! ModelContainer(
            for: UserProfile.self, FoodEntry.self, DishAnalysis.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let question = AnalysisQuestion(id: "q1", text: "Quanto olio?", suggestions: ["Un filo", "Un cucchiaio"])
        let analysis = DishAnalysis(photoFilename: "abc.jpg")
        analysis.status = .toConfirm
        analysis.confidence = .medium
        analysis.confidenceReason = "Condimento non visibile"
        analysis.userDetail = "con parmigiano"
        analysis.chipKeys = ["chip.homemade", "chip.restaurant"]
        analysis.ingredients = [pasta, olio]
        analysis.questions = [question]
        analysis.questionRounds = 2
        analysis.pendingCorrection = "meno olio"
        analysis.attempts = 3
        analysis.providerRaw = "gemini"
        analysis.modelName = "gemini-x"
        analysis.lastErrorCode = "timeout"
        entry.analysis = analysis
        context.insert(entry)
        try! context.save()
        precondition(analysis.entry === entry)

        let snapshot = FoodEntrySnapshot(entry)
        context.delete(entry)
        try! context.save()
        precondition(try! context.fetchCount(FetchDescriptor<DishAnalysis>()) == 0, "cascade delete")

        context.insert(snapshot.makeEntry())
        try! context.save()
        let restored = try! context.fetch(FetchDescriptor<FoodEntry>()).first!
        precondition(restored.id == entry.id && restored.origin == .photoAI && abs(restored.calories - 388.4) < 0.001)
        let a = restored.analysis!
        precondition(a.entry === restored)
        precondition(a.id == analysis.id && a.photoFilename == "abc.jpg" && a.status == .toConfirm)
        precondition(a.confidence == .medium && a.confidenceReason == "Condimento non visibile")
        precondition(a.userDetail == "con parmigiano" && a.chipKeys == ["chip.homemade", "chip.restaurant"])
        precondition(a.ingredients == [pasta, olio] && a.questions == [question])
        precondition(a.questionRounds == 2 && a.pendingCorrection == "meno olio" && a.attempts == 3)
        precondition(a.providerRaw == "gemini" && a.modelName == "gemini-x" && a.lastErrorCode == "timeout")
        precondition(try! context.fetchCount(FetchDescriptor<DishAnalysis>()) == 1)

        // A new analysis starts queued and empty.
        let fresh = DishAnalysis(photoFilename: "x.jpg")
        precondition(fresh.status == .queued && fresh.confidence == nil && fresh.ingredients.isEmpty && fresh.questions.isEmpty)
        checkPayload()
        checkRevisionMerge()
        checkStateMachine()
        checkPhotoDate()
        checkEngineInputs()
        print("Analysis checks passed: totals, applyTotals, origin, snapshot round-trip with analysis, cascade delete, payload validation, revision merge, state machine, photo date, engine inputs.")
    }

    static func checkPhotoDate() {
        let utc = ISO8601DateFormatter().date(from: "2026-12-13T12:05:00Z")
        precondition(PhotoDate.parse(exifDateTimeOriginal: "2026:12:13 13:05:00", offset: "+01:00") == utc)
        precondition(PhotoDate.parse(exifDateTimeOriginal: "2026:12:13 07:05:00", offset: "-05:00") == utc)
        let local = PhotoDate.parse(exifDateTimeOriginal: "2026:12:13 13:05:00", offset: nil)
        var cal = Calendar(identifier: .gregorian); cal.timeZone = .current
        let c = cal.dateComponents([.year, .month, .day, .hour, .minute], from: local!)
        precondition(c.year == 2026 && c.month == 12 && c.day == 13 && c.hour == 13 && c.minute == 5, "senza offset: fuso corrente")
        for bad in ["", "garbage", "2026-12-13 13:05:00", "2026:13:45 99:99:99"] {
            precondition(PhotoDate.parse(exifDateTimeOriginal: bad, offset: "+01:00") == nil, bad)
        }
    }

    /// Valid payload as a dictionary; each check mutates one field and re-encodes.
    static func validPayload() -> [String: Any] {
        [
            "is_food": true, "not_food_reason": "", "dish_name": "Pasta all'olio",
            "confidence": "medium", "confidence_reason": "Condimento non visibile",
            "ingredients": [
                ["id": "i1", "name": "Pasta", "state": "cotta", "grams": 200, "kcal_per_100g": 150, "protein_per_100g": 5, "carbs_per_100g": 30, "fat_per_100g": 1],
                ["id": "i2", "name": "Olio", "state": "crudo", "grams": 10, "kcal_per_100g": 884, "protein_per_100g": 0, "carbs_per_100g": 0, "fat_per_100g": 100],
            ] as [[String: Any]],
            "questions": [["id": "q1", "text": "Quanto olio?", "suggestions": ["Un filo", "Un cucchiaio"]]] as [[String: Any]],
        ]
    }

    static func decode(_ mutate: (inout [String: Any]) -> Void) -> Result<AnalysisPayload, AnalysisValidationError> {
        var json = validPayload()
        mutate(&json)
        let data = try! JSONSerialization.data(withJSONObject: json)
        do { return .success(try AnalysisPayload.decodeValidated(data)) } catch { return .failure(error) }
    }

    static func setIngredient(_ json: inout [String: Any], _ index: Int, _ key: String, _ value: Any) {
        var list = json["ingredients"] as! [[String: Any]]
        list[index][key] = value
        json["ingredients"] = list
    }

    static func checkPayload() {
        let ok = try! decode { _ in }.get()
        precondition(ok.dishName == "Pasta all'olio" && ok.confidence == .medium && ok.storedIngredients.count == 2)
        precondition(abs(ok.storedIngredients.totals.kcal - 388.4) < 0.001 && ok.storedIngredients.allSatisfy { !$0.isManual })
        precondition(ok.questions.count == 1 && ok.questions[0].suggestions == ["Un filo", "Un cucchiaio"])

        func fails(_ expected: AnalysisValidationError, _ mutate: (inout [String: Any]) -> Void, _ line: UInt = #line) {
            guard case .failure(let e) = decode(mutate) else { preconditionFailure("expected \(expected), got success, line \(line)") }
            precondition(e == expected, "expected \(expected), got \(e), line \(line)")
        }
        fails(.invalidIngredient(id: "i1")) { setIngredient(&$0, 0, "kcal_per_100g", 901) }
        fails(.invalidIngredient(id: "i1")) { setIngredient(&$0, 0, "grams", -1) }
        fails(.invalidIngredient(id: "i1")) { setIngredient(&$0, 0, "grams", 3001) }
        fails(.invalidIngredient(id: "i2")) { setIngredient(&$0, 1, "fat_per_100g", 101) }
        fails(.invalidIngredient(id: "i2")) { setIngredient(&$0, 1, "protein_per_100g", -0.5) }
        fails(.invalidIngredient(id: "i1")) { setIngredient(&$0, 0, "name", "  ") }
        fails(.invalidIngredient(id: "")) { setIngredient(&$0, 0, "id", "") }
        precondition(try! decode { setIngredient(&$0, 0, "kcal_per_100g", 900); setIngredient(&$0, 0, "grams", 3000); setIngredient(&$0, 0, "fat_per_100g", 100) }.get().ingredients.count == 2, "limits are inclusive")
        fails(.malformed) { setIngredient(&$0, 0, "grams", "200") }
        fails(.malformed) { $0["confidence"] = "certain" }
        fails(.malformed) { $0.removeValue(forKey: "dish_name") }
        fails(.emptyDishName) { $0["dish_name"] = "  " }
        fails(.duplicateID("i1")) { setIngredient(&$0, 1, "id", "i1") }
        fails(.noIngredients) { $0["ingredients"] = [[String: Any]]() }
        fails(.tooManyQuestions) { $0["questions"] = (1...4).map { ["id": "q\($0)", "text": "?", "suggestions": [String]()] as [String: Any] } }
        fails(.notFood("È un gatto")) { $0["is_food"] = false; $0["not_food_reason"] = "È un gatto" }
        fails(.notFood("È un gatto")) { $0["is_food"] = false; $0["not_food_reason"] = "È un gatto"; $0["ingredients"] = [[String: Any]]() }
        let six = try! decode { $0["questions"] = [["id": "q1", "text": "?", "suggestions": ["a", "b", "c", "d", "e", "f"]] as [String: Any]] }.get()
        precondition(six.questions[0].suggestions == ["a", "b", "c", "d"], "suggestions truncated")

        do {
            _ = try AnalysisPayload.decodeValidated(Data(#"{"is_food": tr"#.utf8))
            preconditionFailure("truncated JSON must throw")
        } catch { precondition(error == .malformed) }

        let fenced = AnalysisPayload.extractJSONObject(from: "Ecco:\n```json\n{\"a\":1}\n```")!
        precondition(try! JSONSerialization.jsonObject(with: fenced) as? [String: Int] == ["a": 1])
        precondition(AnalysisPayload.extractJSONObject(from: "niente") == nil)
        precondition(AnalysisPayload.extractJSONObject(from: "} {") == nil)

        let schema = AnalysisPayload.jsonSchema
        precondition(schema["additionalProperties"] as? Bool == false)
        precondition((schema["required"] as! [String]).sorted() == ["confidence", "confidence_reason", "dish_name", "ingredients", "is_food", "not_food_reason", "questions"])
        let props = schema["properties"] as! [String: [String: Any]]
        precondition(props["confidence"]?["enum"] as? [String] == ["high", "medium", "low"])
        let item = (props["ingredients"]!["items"]) as! [String: Any]
        precondition(item["additionalProperties"] as? Bool == false && (item["required"] as! [String]).count == 8)
        precondition(JSONSerialization.isValidJSONObject(schema))
    }

    static func checkRevisionMerge() {
        func ing(_ id: String, _ name: String, _ grams: Double, manual: Bool = false) -> AnalysisIngredient {
            AnalysisIngredient(id: id, name: name, state: "", grams: grams, kcalPer100g: 100, proteinPer100g: 1, carbsPer100g: 1, fatPer100g: 1, isManual: manual)
        }
        // Manual i1 (150 g) is sent back at 250 g by the model; correction does not name it.
        let kept = RevisionMerge.apply(revised: [ing("i1", "Pasta", 250)], current: [ing("i1", "Pasta", 150, manual: true)], correction: "era pollo")
        precondition(kept == [ing("i1", "Pasta", 150, manual: true)])
        // Correction names it (case and accent insensitive): model grams win, no longer manual.
        let named = RevisionMerge.apply(revised: [ing("i1", "Pasta", 250)], current: [ing("i1", "Pasta", 150, manual: true)], correction: "la PASTA era 250 grammi")
        precondition(named == [ing("i1", "Pasta", 250)])
        let accent = RevisionMerge.apply(revised: [ing("i1", "Perù", 250)], current: [ing("i1", "Perù", 150, manual: true)], correction: "peru")
        precondition(accent[0].grams == 250 && !accent[0].isManual)
        // Manual ingredient dropped by the model is restored at the end, unless named.
        let current = [ing("i1", "Pasta", 150, manual: true), ing("i2", "Olio", 10)]
        let restored = RevisionMerge.apply(revised: [ing("i3", "Riso", 80)], current: current, correction: "c'era solo riso")
        precondition(restored.map(\.id) == ["i3", "i1"] && restored[1] == current[0], "manual restored, non-manual i2 stays removed")
        let removedByName = RevisionMerge.apply(revised: [ing("i3", "Riso", 80)], current: current, correction: "niente pasta")
        precondition(removedByName.map(\.id) == ["i3"])
        // New ids are accepted.
        precondition(RevisionMerge.apply(revised: [ing("i1", "Pasta", 100), ing("i3", "Parmigiano", 10)], current: [ing("i1", "Pasta", 100)], correction: "").map(\.id) == ["i1", "i3"])
        // Empty name never counts as cited.
        precondition(RevisionMerge.apply(revised: [ing("i1", "", 250)], current: [ing("i1", "", 150, manual: true)], correction: "qualcosa")[0].grams == 150)
    }

    static func checkStateMachine() {
        func p(_ status: AnalysisStatus, attempts: Int = 0, rounds: Int = 0, code: String? = nil) -> AnalysisProgress {
            AnalysisProgress(status: status, attempts: attempts, questionRounds: rounds, lastErrorCode: code)
        }
        // Retryable: backoff 2 s, 10 s, then failed on the third attempt.
        let first = AnalysisStateMachine.afterFailure(p(.analyzing), error: .server)
        precondition(first.progress == p(.queued, attempts: 1, code: "server") && first.retryAfter == 2)
        let second = AnalysisStateMachine.afterFailure(first.progress, error: .timeout)
        precondition(second.progress.status == .queued && second.progress.attempts == 2 && second.retryAfter == 10)
        let third = AnalysisStateMachine.afterFailure(p(.analyzing, attempts: 2), error: .server)
        precondition(third.progress == p(.failed, attempts: 3, code: "server") && third.retryAfter == nil)
        // Offline: wait for the network, attempts untouched.
        let off = AnalysisStateMachine.afterFailure(p(.analyzing, attempts: 1), error: .offline)
        precondition(off.progress.status == .queued && off.progress.attempts == 1 && off.retryAfter == nil)
        // Non-retryable: failed with the error code, attempts untouched.
        let key = AnalysisStateMachine.afterFailure(p(.analyzing), error: .invalidKey)
        precondition(key.progress == p(.failed, code: "invalidKey") && key.retryAfter == nil)
        // A failed revision gives the earlier estimate back to confirm, with the error; offline still waits in the queue.
        let revision = AnalysisStateMachine.afterFailure(p(.analyzing), error: .invalidResponse, hasEstimate: true)
        precondition(revision.progress == p(.toConfirm, code: "invalidResponse") && revision.retryAfter == nil)
        let revisionRetry = AnalysisStateMachine.afterFailure(p(.analyzing), error: .server, hasEstimate: true)
        precondition(revisionRetry.progress.status == .queued && revisionRetry.retryAfter == 2)
        precondition(AnalysisStateMachine.afterFailure(p(.analyzing, attempts: 2), error: .server, hasEstimate: true).progress == p(.toConfirm, attempts: 3, code: "server"))
        precondition(AnalysisStateMachine.afterFailure(p(.analyzing), error: .offline, hasEstimate: true).progress.status == .queued)
        let notFood = AnalysisStateMachine.afterFailure(p(.analyzing), error: .notFood("mano"))
        precondition(notFood.progress.status == .failed && notFood.progress.lastErrorCode == "notFood:mano")
        // Success: questions only while rounds < 2; counters and error reset.
        let asked = AnalysisStateMachine.afterSuccess(p(.analyzing, attempts: 2, code: "server"), questionCount: 2)
        precondition(asked == p(.needsDetail, rounds: 1))
        precondition(AnalysisStateMachine.afterSuccess(p(.analyzing, rounds: 1), questionCount: 1).questionRounds == 2)
        precondition(AnalysisStateMachine.afterSuccess(p(.analyzing, rounds: 2), questionCount: 2) == p(.toConfirm, rounds: 2))
        precondition(AnalysisStateMachine.afterSuccess(p(.analyzing), questionCount: 0) == p(.toConfirm))
        precondition(AnalysisStateMachine.allowsQuestions(p(.analyzing, rounds: 1)) && !AnalysisStateMachine.allowsQuestions(p(.analyzing, rounds: 2)))
        // Relaunch: only an orphaned analyzing goes back to queued.
        precondition(AnalysisStateMachine.recoverOnLaunch(p(.analyzing, attempts: 1), hasLiveTask: false) == p(.queued, attempts: 1))
        precondition(AnalysisStateMachine.recoverOnLaunch(p(.analyzing), hasLiveTask: true).status == .analyzing)
        for s in [AnalysisStatus.queued, .needsDetail, .toConfirm, .confirmed, .failed] {
            precondition(AnalysisStateMachine.recoverOnLaunch(p(s), hasLiveTask: false) == p(s))
        }
        // Backoff: a queued retry waits for its slot whoever calls pump().
        let now = Date(timeIntervalSince1970: 1000)
        precondition(AnalysisStateMachine.isDue(notBefore: nil, now: now))
        precondition(AnalysisStateMachine.isDue(notBefore: now, now: now))
        precondition(AnalysisStateMachine.isDue(notBefore: now.addingTimeInterval(-1), now: now))
        precondition(!AnalysisStateMachine.isDue(notBefore: now.addingTimeInterval(10), now: now))
    }

    static func checkEngineInputs() {
        let pasta = AnalysisIngredient(id: "i1", name: "Pasta", state: "cotta", grams: 200, kcalPer100g: 150, proteinPer100g: 5, carbsPer100g: 30, fatPer100g: 1, isManual: false)
        let olio = AnalysisIngredient(id: "i2", name: "Olio", state: "crudo", grams: 10, kcalPer100g: 884, proteinPer100g: 0, carbsPer100g: 0, fatPer100g: 100, isManual: true)
        // Context sent to the model: the copy-deck phrase of each chip, then the user's detail.
        precondition(AnalysisContext.text(chipKeys: ["chip.fried", "chip.half"], userDetail: "  con parmigiano\n") == "Il piatto era fritto. Ho mangiato solo metà della porzione nella foto. con parmigiano")
        precondition(AnalysisContext.text(chipKeys: ["chip.oilButter", "chip.sauce", "chip.large"], userDetail: "") == "Il piatto è cucinato o condito con olio o burro. Il piatto contiene salsa o condimento. La porzione è abbondante rispetto a una porzione normale.")
        precondition(AnalysisContext.text(chipKeys: ["chip.unknown"], userDetail: " ") == "")
        // The current analysis goes to the model in the response schema, so a revision answers in the same shape.
        let current = AnalysisContext.currentJSON(dishName: "Pasta all'olio", confidence: .medium, confidenceReason: "Olio non visibile", ingredients: [pasta, olio])
        let echoed = try! AnalysisPayload.decodeValidated(Data(current.utf8))
        precondition(echoed.dishName == "Pasta all'olio" && echoed.confidence == .medium && echoed.questions.isEmpty)
        // isManual is app state: the model never sees it.
        precondition(echoed.storedIngredients.map(\.id) == ["i1", "i2"] && echoed.storedIngredients[1].grams == 10 && echoed.storedIngredients[1].kcalPer100g == 884)
        precondition(!current.contains("isManual") && !current.contains("is_manual"))

        // Transport errors: cancel is not an error; a local server unreachable on a working network is the local-network permission.
        precondition(AnalysisResponseParser.transportError(.cancelled, isLocalProvider: false, networkSatisfied: true) == nil)
        precondition(AnalysisResponseParser.transportError(.notConnectedToInternet, isLocalProvider: false, networkSatisfied: true) == .offline)
        precondition(AnalysisResponseParser.transportError(.notConnectedToInternet, isLocalProvider: true, networkSatisfied: false) == .offline)
        precondition(AnalysisResponseParser.transportError(.notConnectedToInternet, isLocalProvider: true, networkSatisfied: true) == .localNetworkDenied)
        precondition(AnalysisResponseParser.transportError(.networkConnectionLost, isLocalProvider: false, networkSatisfied: true) == .offline)
        precondition(AnalysisResponseParser.transportError(.timedOut, isLocalProvider: true, networkSatisfied: true) == .timeout)
        precondition(AnalysisResponseParser.transportError(.cannotConnectToHost, isLocalProvider: false, networkSatisfied: true) == .unreachable)
        precondition(AnalysisResponseParser.transportError(.cannotFindHost, isLocalProvider: true, networkSatisfied: true) == .unreachable)
        precondition(AnalysisResponseParser.transportError(.badServerResponse, isLocalProvider: false, networkSatisfied: true) == .server)
    }
}
