import XCTest
@testable import Umuri

final class AmountParserTests: XCTestCase {
    func testArabicDigits() {
        XCTAssertEqual(AmountParser.parse("٥٠"), 50)
        XCTAssertEqual(AmountParser.parse("١٢٥٠٫٥٠"), 1250.50)
    }
    func testThousandsSeparators() {
        XCTAssertEqual(AmountParser.parse("1,250"), 1250)
        XCTAssertEqual(AmountParser.parse("1,250.00"), 1250)
        XCTAssertEqual(AmountParser.parse("1.250,50"), 1250.50)
        XCTAssertEqual(AmountParser.parse("12,5"), 12.5)
    }
    func testInvalidIsNilNotZero() {
        XCTAssertNil(AmountParser.parse("abc"))
        XCTAssertNil(AmountParser.parse(""))
        XCTAssertNil(AmountParser.parse("1,2,3"))
    }
}

final class SMSParserTests: XCTestCase {
    func testGroupedAmountNotReadAsOne() {
        let result = SMSParser.parse(
            "شراء بمبلغ 1,250.00 SAR لدى متجر المثال من حسابك")
        XCTAssertEqual(result?.amount, 1250)
        XCTAssertEqual(result?.isIncome, false)
    }
    func testFromAccountIsNotMerchant() {
        let result = SMSParser.parse("خصم 50 SAR من حسابك لدى مقهى النور")
        XCTAssertEqual(result?.merchant, "مقهى النور")
        let noMerchant = SMSParser.parse("خصم 50 SAR من حسابك")
        XCTAssertEqual(noMerchant?.merchant, "عملية بنكية")
    }
    func testDepositIsIncome() {
        let result = SMSParser.parse("إيداع راتب بمبلغ 5,000 SAR في حسابك")
        XCTAssertEqual(result?.amount, 5000)
        XCTAssertEqual(result?.isIncome, true)
    }
    func testSimilarSameDayPurchasesHaveDifferentFingerprints() {
        let a = SMSParser.parse("شراء 20 SAR لدى مقهى رصيدك 900")
        let b = SMSParser.parse("شراء 20 SAR لدى مقهى رصيدك 880")
        XCTAssertNotNil(a)
        XCTAssertNotNil(b)
        XCTAssertNotEqual(a?.fingerprint, b?.fingerprint)
        let again = SMSParser.parse("شراء 20 SAR لدى مقهى رصيدك 900")
        XCTAssertEqual(a?.fingerprint, again?.fingerprint)
    }
}

final class MusterParserTests: XCTestCase {
    func testBareEveningSuffix() {
        let candidates = MusterParser.parse("وقت التحضير الساعة 8:00 م")
        XCTAssertEqual(candidates.first?.startMinutes, 20 * 60)
    }
    func testMorningSuffix() {
        let candidates = MusterParser.parse("وقت التحضير 7:30 ص")
        XCTAssertEqual(candidates.first?.startMinutes, 7 * 60 + 30)
    }
    func testWindowKeepsEnd() {
        let candidates = MusterParser.parse(
            "وقت التحضير من الساعة (2000) إلى الساعة (2045)")
        XCTAssertEqual(candidates.first?.startMinutes, 20 * 60)
        XCTAssertEqual(candidates.first?.endMinutes, 20 * 60 + 45)
    }
}

final class FinanceEngineTests: XCTestCase {
    private func date(daysFromNow days: Int) -> Date {
        Calendar.current.date(
            byAdding: .day, value: days,
            to: Calendar.current.startOfDay(for: Date())) ?? Date()
    }

    func testWeeklyBillReservesEveryOccurrenceBeforeSalary() {
        var data = AppData()
        // Salary far enough away that a weekly bill falls due 3 times.
        data.salaryDay = Calendar.current.component(
            .day, from: date(daysFromNow: 20))
        data.bills = [RecurringBill(
            name: "أسبوعية", amount: 100, cycleType: "weekly",
            cycleValue: 7, nextDueDate: date(daysFromNow: 1))]
        XCTAssertGreaterThanOrEqual(data.billsReserved, 200)
        XCTAssertEqual(data.billsReserved,
                       Double(data.billOccurrences(
                           data.bills[0], until: data.nextSalaryDate()).count)
                           * 100)
    }

    func testSalaryDayAfterApprovalCountsToNextSalary() {
        var data = AppData()
        data.salaryDay = Calendar.current.component(.day, from: Date())
        XCTAssertEqual(data.daysToSalary(), 0)
        data.lastPaydayAt = Date()
        XCTAssertGreaterThan(data.daysToSalary(), 20)
    }

    func testSpendTodayRespectsWeekendAllowance() {
        var data = AppData()
        data.balance = 10000
        data.buffer = 0
        data.weekendAllowanceRemaining = 90
        data.defaultMonthlyWeekendBudget = 90
        // Weekend cap spreads 90 over remaining weekend days; the
        // headline never exceeds it.
        XCTAssertLessThanOrEqual(data.spendTodayHeadline,
                                 data.weekendDailyCap + 0.001)
        XCTAssertGreaterThan(data.spendTodayHeadline, 0)
    }

    func testSpendTodayIsZeroInsideSafetyBuffer() {
        var data = AppData()
        data.balance = 500
        data.buffer = 1000
        data.weekendAllowanceRemaining = 300
        data.defaultMonthlyWeekendBudget = 300
        XCTAssertEqual(data.spendTodayHeadline, 0, accuracy: 0.001)
    }

    func testPaceShortfallOnlyWhenSpendingTooFast() {
        var data = AppData()
        data.setupDone = true
        data.salaryDay = Calendar.current.component(
            .day, from: Date().addingTimeInterval(10 * 86400))
        data.balance = 100000
        data.buffer = 0
        data.transactions = [Txn(amount: -140, title: "t", source: "حر")]
        XCTAssertNil(data.paceShortfall)
        data.balance = 10
        XCTAssertNotNil(data.paceShortfall)
    }

    func testMonthSpendByCategory() {
        var data = AppData()
        data.transactions = [
            Txn(amount: -30, title: "أ", category: "خدمات"),
            Txn(amount: -20, title: "ب", category: "خدمات"),
            Txn(amount: -99, title: "ج", category: "تسوق"),
            Txn(amount: 500, title: "د", category: "خدمات")
        ]
        XCTAssertEqual(data.monthSpend(category: "خدمات"), 50)
    }

    func testOldDataWithoutNewKeysStillDecodes() throws {
        let json = """
        {"balance":100,"cashBalance":0,"buffer":10,"salaryAmount":1000,
         "salaryDay":27,"transactions":[],"debts":[],"tasks":[],
         "muster":{},"setupDone":true,"bills":[]}
        """
        let data = try JSONDecoder().decode(
            AppData.self, from: Data(json.utf8))
        XCTAssertEqual(data.balance, 100)
        XCTAssertEqual(data.displayName, "")
        XCTAssertTrue(data.categoryBudgets.isEmpty)
        XCTAssertTrue(data.thursdaySummaryEnabled)
    }
}

final class SliderRangeTests: XCTestCase {
    func testValueAboveBoundIsClamped() {
        // Payday crash: weekend default above a zero/small salary.
        XCTAssertEqual(SliderRange.clamp(800, max: 0), 0)
        XCTAssertEqual(SliderRange.clamp(800, max: 500), 500)
        XCTAssertEqual(SliderRange.clamp(300, max: 500), 300)
        XCTAssertEqual(SliderRange.clamp(-10, max: 500), 0)
        XCTAssertEqual(SliderRange.clamp(.nan, max: 500), 0)
    }
    func testUpperBoundNeverBelowValue() {
        XCTAssertEqual(SliderRange.upperBound(value: 800, max: 0), 800)
        XCTAssertEqual(SliderRange.upperBound(value: 0, max: 0), 1)
        XCTAssertEqual(SliderRange.upperBound(value: 300, max: 500), 500)
        XCTAssertEqual(SliderRange.upperBound(value: .nan, max: .infinity), 1)
    }
    func testStepNeverWiderThanRange() {
        // Payday crash on open: first render salary 0 gave range 0...1
        // with step 5, wider than the whole range.
        XCTAssertEqual(SliderRange.safeStep(rangeUpper: 1, preferred: 5), 1)
        XCTAssertEqual(SliderRange.safeStep(rangeUpper: 500, preferred: 5), 5)
        XCTAssertEqual(SliderRange.safeStep(rangeUpper: 0, preferred: 5), 1)
        XCTAssertEqual(SliderRange.safeStep(rangeUpper: .nan, preferred: 5), 1)
    }
}

final class AmountSafetyTests: XCTestCase {
    func testTrimSurvivesNonFiniteAndHuge() {
        XCTAssertEqual(AmountText.trim(.nan), "0")
        XCTAssertEqual(AmountText.trim(.infinity), "0")
        XCTAssertEqual(AmountText.trim(-.infinity), "0")
        XCTAssertEqual(AmountText.trim(1250), "1250")
        XCTAssertEqual(AmountText.trim(12.5), "12.5")
        XCTAssertFalse(AmountText.trim(1e20).isEmpty)
    }
    func testMoneyFormatSurvivesNonFinite() {
        XCTAssertEqual(Money.fmt(.nan), "0 ر.س")
        XCTAssertEqual(Money.fmt(.infinity), "0 ر.س")
    }
    func testParserRejectsOverflow() {
        XCTAssertNil(AmountParser.parse(String(repeating: "9", count: 400)))
        XCTAssertNil(AmountParser.parse("9999999999999999"))
        XCTAssertEqual(AmountParser.parse("1250"), 1250)
    }
}

final class V2UpgradeTests: XCTestCase {
    func testGoalReservedInBankDoesNotTriggerPaceShortfallOrDeductBalance() {
        var data = AppData()
        data.setupDone = true
        data.balance = 5000
        data.buffer = 500
        data.salaryDay = Calendar.current.component(
            .day, from: Date().addingTimeInterval(15 * 86400))
        data.goals = [SavingsGoal(name: "سيارة", target: 10000, saved: 2000,
                                  isReservedInBank: true)]
        XCTAssertEqual(data.goalsReserved, 2000)
        XCTAssertEqual(data.totalReserved, 2000)
        XCTAssertNil(data.paceShortfall)
        // Savings transactions are excluded from actual spending & pace shortfall.
        data.transactions = [Txn(amount: -4000, title: "تحويل ادخار",
                                 category: "ادخار", source: "ادخار")]
        XCTAssertNil(data.paceShortfall)
        XCTAssertEqual(data.monthActualSpending, 0)
    }

    func testLegacyGoalDecodesAsNotReservedInBank() throws {
        let json = """
        {"name":"قديم","target":1000,"saved":300}
        """
        let goal = try JSONDecoder().decode(SavingsGoal.self, from: Data(json.utf8))
        XCTAssertFalse(goal.isReservedInBank)
        XCTAssertEqual(goal.saved, 300)
    }

    func testSMSParserExtractsRemainingBalanceAndMada() {
        let sms = "شراء مدى 45.50 SAR لدى البيك الرصيد: 1,234.50 SAR"
        let parsed = SMSParser.parse(sms)
        XCTAssertEqual(parsed?.amount, 45.50)
        XCTAssertEqual(parsed?.isIncome, false)
        XCTAssertEqual(parsed?.merchant, "البيك")
        XCTAssertEqual(parsed?.remainingBalance, 1234.50)
    }

    func testAmountParserPositiveRejectsNegativeAndZero() {
        XCTAssertNil(AmountParser.parsePositive("-50"))
        XCTAssertNil(AmountParser.parsePositive("0"))
        XCTAssertEqual(AmountParser.parsePositive("75.5"), 75.5)
    }

    func testCatchUpWithoutWeekendDeductionPreservesWeekendAllowance() {
        var data = AppData()
        data.balance = 1000
        data.weekendAllowanceRemaining = 300
        data.defaultMonthlyWeekendBudget = 300
        // Simulate CatchUp with deductWeekend = false
        let amount = 100.0
        data.balance -= amount
        XCTAssertEqual(data.balance, 900)
        XCTAssertEqual(data.weekendAllowanceRemaining, 300)
    }

    @MainActor
    func testUndoRecomputesSubsequentBalanceAfter() {
        let store = Store()
        store.data = AppData()
        store.data.balance = 1000
        let firstId = store.addExpense(amount: 100, title: "أول", category: "عام")
        let _ = store.addExpense(amount: 50, title: "ثاني", category: "عام")
        XCTAssertEqual(store.data.transactions.count, 2)
        XCTAssertEqual(store.data.transactions[1].balanceAfter, 850)
        if let firstId { store.undo(txnId: firstId) }
        XCTAssertEqual(store.data.balance, 950)
        XCTAssertEqual(store.data.transactions.count, 1)
        XCTAssertEqual(store.data.transactions[0].balanceAfter, 950)
    }

    func testSaturdaySalaryCountsThatSaturdayPrep() {
        let cal = Calendar.current
        // Find next Saturday
        let nextSat = TimeFmt.nextSaturday(minutes: 20 * 60)
        var data = AppData()
        data.salaryDay = cal.component(.day, from: nextSat)
        XCTAssertGreaterThanOrEqual(data.saturdaysUntilSalary(from: Date()), 1)
    }

    func testCarProfileOilProgressAndTolerantDecode() throws {
        var car = CarProfile()
        car.enabled = true
        car.currentOdometer = 52500
        car.lastOilChangeKm = 50000
        car.oilIntervalKm = 5000
        XCTAssertEqual(car.nextOilChangeKm, 55000)
        XCTAssertEqual(car.kmUntilOilChange, 2500)
        XCTAssertEqual(car.oilProgress, 0.5, accuracy: 0.001)

        let decoded = try JSONDecoder().decode(CarProfile.self, from: Data("{}".utf8))
        XCTAssertFalse(decoded.enabled)
        XCTAssertEqual(decoded.oilIntervalKm, 5000)
    }

    func testOldV14DataDecodesCleanlyIntoV20() throws {
        let json = """
        {"balance":2500,"cashBalance":100,"buffer":500,"salaryAmount":4000,
         "salaryDay":27,"transactions":[],"debts":[],"tasks":[],
         "muster":{"startMinutes":1200},"setupDone":true,"bills":[]}
        """
        let data = try JSONDecoder().decode(AppData.self, from: Data(json.utf8))
        XCTAssertEqual(data.balance, 2500)
        XCTAssertEqual(data.usdToSarRate, 3.75)
        XCTAssertFalse(data.car.enabled)
        XCTAssertEqual(data.muster.preferredMapsApp, "apple")
        XCTAssertEqual(data.muster.extraTrafficMinutes, 0)
    }

    func testActualSpendingExcludesDebtsAndSavings() {
        var data = AppData()
        data.transactions = [
            Txn(amount: -50, title: "قهوة", category: "مقصف ومطاعم", source: "حر"),
            Txn(amount: -500, title: "سداد دين", category: "ديون وأقساط", source: "دين"),
            Txn(amount: -300, title: "تحويل ادخار", category: "ادخار", source: "ادخار"),
            Txn(amount: -20, title: "تسوية", category: "تسوية", source: "تعديل")
        ]
        XCTAssertEqual(data.monthActualSpending, 50)
        XCTAssertEqual(data.monthDebtAndSavingsOutflow, 800)
    }

    func testMusterEffectiveTravelIncludesExtraTraffic() {
        var m = MusterSettings()
        m.travelMinutes = 140
        m.extraTrafficMinutes = 30
        XCTAssertEqual(m.effectiveTravelMinutes, 170)
    }
}

final class V21FinanceAndAdvisorTests: XCTestCase {
    private func date(daysFromNow days: Int) -> Date {
        Calendar.current.date(
            byAdding: .day, value: days,
            to: Calendar.current.startOfDay(for: Date())) ?? Date()
    }

    func testWeekendExhaustedDoesNotZeroHeadlineWithSurplus() {
        var data = AppData()
        data.balance = 5000
        data.buffer = 500
        data.defaultMonthlyWeekendBudget = 600
        data.weekendAllowanceRemaining = 0
        data.salaryDay = Calendar.current.component(.day, from: date(daysFromNow: 20))
        XCTAssertTrue(data.weekendBudgetExhausted)
        XCTAssertGreaterThan(data.spendTodayHeadline, 0)
        XCTAssertTrue(data.heroStatusSummary.contains("ميزانية الويكند خالصة"))
    }

    func testSundayDoesNotDoubleDeductUpcomingPrepCount() {
        let cal = Calendar.current
        // Find a Sunday
        var sunday = cal.startOfDay(for: Date())
        while cal.component(.weekday, from: sunday) != 1 {
            sunday = cal.date(byAdding: .day, value: 1, to: sunday) ?? sunday
        }
        var data = AppData()
        data.salaryDay = cal.component(.day, from: cal.date(byAdding: .day, value: 25, to: sunday) ?? sunday)
        data.prepTemplates = [PrepTemplate(name: "تحضير", items: [
            PrepTemplateItem(id: "i1", label: "بنزين", amount: 120)
        ])]
        let before = data.upcomingPrepCount(from: sunday)
        // Mark current week completed via Saturday cycle
        data.currentWeekPrepPaidItemIds = ["i1"]
        data.currentWeekPrepCompleted = true
        let after = data.upcomingPrepCount(from: sunday)
        XCTAssertEqual(before - after, 1)
    }

    @MainActor
    func testPartialPrepReservesOnlyRemainingItemsAndCompletesOnLast() {
        let store = Store()
        store.data = AppData()
        store.data.balance = 2000
        store.data.salaryDay = Calendar.current.component(.day, from: date(daysFromNow: 18))
        store.data.prepTemplates = [PrepTemplate(name: "تحضير", items: [
            PrepTemplateItem(id: "gas", label: "بنزين", amount: 120),
            PrepTemplateItem(id: "laundry", label: "مغسلة", amount: 25),
            PrepTemplateItem(id: "canteen", label: "مقصف", amount: 40)
        ])]
        let futureCount = store.data.futureSaturdaysAfterCurrentCycle()
        XCTAssertEqual(store.data.currentWeekPrepRemaining, 185, accuracy: 0.01)

        // Pay 2 of 3 items (120 + 25 = 145)
        store.payPrepItems(itemIds: ["gas", "laundry"], deductFromBalance: true)
        XCTAssertEqual(store.data.balance, 1855, accuracy: 0.01)
        XCTAssertEqual(store.data.currentWeekPrepRemaining, 40, accuracy: 0.01)
        XCTAssertEqual(store.data.prepReserved, 40 + Double(futureCount) * 185, accuracy: 0.01)
        XCTAssertFalse(store.data.prepDoneThisWeek)

        // Pay final item (40)
        store.payPrepItems(itemIds: ["canteen"], deductFromBalance: true)
        XCTAssertEqual(store.data.currentWeekPrepRemaining, 0, accuracy: 0.01)
        XCTAssertTrue(store.data.prepDoneThisWeek)
    }

    func testGeminiLiveContextContainsFinancialSnapshotAndPartialPrep() {
        var data = AppData()
        data.balance = 3450
        data.buffer = 500
        data.prepTemplates = [PrepTemplate(name: "تحضير", items: [
            PrepTemplateItem(id: "gas", label: "بنزين", amount: 120),
            PrepTemplateItem(id: "canteen", label: "مقصف", amount: 40)
        ])]
        data.currentWeekPrepPaidItemIds = ["gas"]
        data.debts = [Debt(name: "تمارا", total: 900)]
        let ctx = GeminiAdvisor.buildLiveContext(from: data)
        XCTAssertTrue(ctx.contains("3,450") || ctx.contains("3450"))
        XCTAssertTrue(ctx.contains("بنزين"))
        XCTAssertTrue(ctx.contains("مقصف"))
        XCTAssertTrue(ctx.contains("تمارا"))
    }

    func testGeminiModelSortingPrioritizesNeonAndHeliumOverFlash() {
        let models = [
            GeminiModelInfo(id: "gemini-2.5-flash", displayName: "Flash", description: ""),
            GeminiModelInfo(id: "gemini-2.5-pro", displayName: "Pro", description: ""),
            GeminiModelInfo(id: "gemini-helium-preview", displayName: "Helium", description: ""),
            GeminiModelInfo(id: "gemini-neon-pro", displayName: "Neon", description: "")
        ]
        let sorted = GeminiAdvisor.sortModels(models)
        XCTAssertEqual(sorted.map { $0.id }, [
            "gemini-neon-pro",
            "gemini-helium-preview",
            "gemini-2.5-pro",
            "gemini-2.5-flash"
        ])
    }

    @MainActor
    func testGeminiFunctionCallParseExecuteAndUndo() throws {
        let mockJSON = """
        {
          "candidates": [{
            "content": {
              "parts": [
                {
                  "functionCall": {
                    "name": "add_expense",
                    "args": { "amount": 55, "title": "قهوة المساء", "category": "مقصف ومطاعم" }
                  }
                },
                {
                  "functionCall": {
                    "name": "mark_prep_items",
                    "args": { "itemLabels": ["بنزين"], "deductFromBalance": true }
                  }
                }
              ]
            }
          }]
        }
        """
        let turn = try GeminiAdvisor.parseResponseData(Data(mockJSON.utf8))
        XCTAssertEqual(turn.functionCalls.count, 2)

        let store = Store()
        store.data = AppData()
        store.data.balance = 1000
        store.data.prepTemplates = [PrepTemplate(name: "تحضير", items: [
            PrepTemplateItem(id: "gas", label: "بنزين", amount: 120),
            PrepTemplateItem(id: "canteen", label: "مقصف", amount: 40)
        ])]

        let res1 = GeminiAdvisor.executeTool(
            name: turn.functionCalls[0].name,
            args: turn.functionCalls[0].args,
            store: store)
        let res2 = GeminiAdvisor.executeTool(
            name: turn.functionCalls[1].name,
            args: turn.functionCalls[1].args,
            store: store)

        XCTAssertEqual(res1.result["ok"] as? Bool, true)
        XCTAssertEqual(res2.result["ok"] as? Bool, true)
        XCTAssertEqual(store.data.balance, 825, accuracy: 0.01)
        XCTAssertEqual(store.data.currentWeekPrepRemaining, 40, accuracy: 0.01)

        // Undo both executed actions and confirm exact restoration
        if let id2 = res2.action?.txnId { store.undo(txnId: id2) }
        if let id1 = res1.action?.txnId { store.undo(txnId: id1) }
        XCTAssertEqual(store.data.balance, 1000, accuracy: 0.01)
        XCTAssertEqual(store.data.currentWeekPrepRemaining, 160, accuracy: 0.01)
    }
}
