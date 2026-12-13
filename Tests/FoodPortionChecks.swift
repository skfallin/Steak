import Foundation

@main
struct FoodPortionChecks {
    static func main() {
        var portion = FoodPortion(servingGrams: 180)
        precondition(portion.unit == .servings && portion.grams == 180)
        portion.amountText = "2"
        precondition(portion.grams == 360)

        let burger = OFFProduct(
            barcode: "", name: "Burger", brand: "",
            kcalPer100g: 250, proteinPer100g: 20, carbsPer100g: 5, fatPer100g: 15,
            servingQuantityGrams: 180, servingSizeLabel: "1 burger (180 g)", quantityLabel: ""
        )
        let nutrition = burger.scaled(grams: portion.grams!)
        precondition(nutrition.calories == 900 && nutrition.protein == 72)
        precondition(nutrition.carbs == 18 && nutrition.fat == 54)

        portion.selectUnit(.grams)
        precondition(portion.unit == .grams && portion.amount == 360 && portion.grams == 360)
        precondition(portion.amountText == "360")
        portion.selectUnit(.servings)
        precondition(portion.amount == 2 && portion.grams == 360)

        for text in ["0.5", "0,5", " 0,5\n"] {
            portion.amountText = text
            precondition(portion.grams == 90)
        }
        for text in ["", "0", "-1", "NaN", "inf", "1e309", "56", "abc"] {
            portion.amountText = text
            precondition(portion.grams == nil, "Expected invalid portion for \(text)")
        }
        portion.selectUnit(.grams)
        precondition(portion.amountText.isEmpty && portion.grams == nil)

        for serving in [nil, 0, -180, Double.nan, .infinity, 10_001] as [Double?] {
            var unavailable = FoodPortion(servingGrams: serving)
            precondition(unavailable.servingGrams == nil)
            precondition(unavailable.unit == .grams && unavailable.grams == 100)
            unavailable.selectUnit(.servings)
            precondition(unavailable.unit == .grams)
        }

        var fractional = FoodPortion(servingGrams: 180.25)
        precondition(fractional.grams == 180.25)
        fractional.selectUnit(.grams)
        precondition(fractional.amount == 180.25)
        fractional.amountText = "125.75"
        for _ in 0..<10 {
            fractional.selectUnit(.servings)
            fractional.selectUnit(.grams)
        }
        precondition(abs(fractional.grams! - 125.75) < 0.000001)

        var maximum = FoodPortion(servingGrams: 10_000)
        precondition(maximum.grams == 10_000)
        maximum.amountText = "1.01"
        precondition(maximum.grams == nil)

        // Open Food Facts parsing: fallback name, kJ-only energy, ml servings.
        let drink = OpenFoodFactsService.parse([
            "generic_name": "Sparkling drink",
            "quantity": "330 ml",
            "nutriments": ["energy_100g": 418.4],
            "serving_quantity": "330",
            "serving_quantity_unit": "ml",
        ], barcode: "")
        precondition(drink?.name == "Sparkling drink" && drink?.quantityLabel == "330 ml")
        precondition(abs((drink?.kcalPer100g ?? 0) - 100) < 0.001)
        precondition(drink?.servingQuantityGrams == 330)
        let named = OpenFoodFactsService.parse(["product_name": "Bread", "generic_name": "Loaf"], barcode: "")
        precondition(named?.name == "Bread" && named?.hasNutrition == false)
        precondition(OpenFoodFactsService.parse(["brands": "Nameless"], barcode: "") == nil)
        let tagged = OpenFoodFactsService.parse(["product_name": "Bar", "brands": ["xx:Veloforte", "Ferrero"]], barcode: "")
        precondition(tagged?.brand == "Veloforte, Ferrero")
        precondition(OpenFoodFactsService.parse(["product_name": "Bar", "brands": "xx:Veloforte"], barcode: "")?.brand == "Veloforte")
        precondition(OpenFoodFactsService.parse(["product_name": "Bar", "brands": "xx:Veloforte, yy:Altro"], barcode: "")?.brand == "Veloforte, Altro")
        precondition(OpenFoodFactsService.parse(["product_name": "Bar", "brands": " xx:Foo"], barcode: "")?.brand == "Foo")

        print("Food portion checks passed: servings, nutrition, decimals, unit conversion, invalid input and limits.")
    }
}
