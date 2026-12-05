import Foundation

/// Open Food Facts: gratis, open voedingsdatabase (ODbL), geen API-sleutel nodig.
enum OpenFoodFacts {
    struct BarcodeResult {
        let food: Food?
        let name: String?
    }

    private static let fields = "code,product_name,product_name_nl,generic_name_nl,brands,nutriments,serving_size,serving_quantity"

    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        config.httpAdditionalHeaders = ["User-Agent": "FitLog-iOS/1.0", "Accept": "application/json"]
        return URLSession(configuration: config)
    }()

    private static let queryAllowed: CharacterSet = {
        var set = CharacterSet.urlQueryAllowed
        set.remove(charactersIn: "&=+?#")
        return set
    }()

    private static func fetchJSON(_ url: URL) async throws -> [String: Any] {
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw URLError(.cannotParseResponse)
        }
        return object
    }

    private static func number(_ value: Any?) -> Double? {
        if let d = value as? Double { return d.isFinite ? d : nil }
        if let i = value as? Int { return Double(i) }
        if let s = value as? String { return Double(s.replacingOccurrences(of: ",", with: ".")) }
        return nil
    }

    private static func r1(_ v: Double) -> Double { (v * 10).rounded() / 10 }

    /// Zet een Open Food Facts-product om naar een Food. Nil als voedingswaarden of naam ontbreken.
    static func normalize(_ p: [String: Any]) -> Food? {
        let n = p["nutriments"] as? [String: Any] ?? [:]
        var kcal = number(n["energy-kcal_100g"])
        if kcal == nil, let kj = number(n["energy-kj_100g"]) { kcal = kj / 4.184 }
        if kcal == nil, let e = number(n["energy_100g"]) { kcal = e / 4.184 } // energy_100g is in kJ
        guard let energy = kcal else { return nil }

        let candidates = [p["product_name_nl"], p["product_name"], p["generic_name_nl"]]
        let names = candidates.compactMap { ($0 as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard let name = names.first else { return nil }

        let code = (p["code"] as? String) ?? ""
        var brand = ""
        if let b = p["brands"] as? String {
            brand = b
        } else if let list = p["brands"] as? [String] {
            brand = list.joined(separator: ",")
        }
        brand = brand.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""

        var serving: Serving? = nil
        if let g = number(p["serving_quantity"]), g > 0, g < 2000 {
            serving = Serving(label: "1 portie", g: g.rounded())
        }

        return Food(
            id: "off:" + code,
            name: name,
            brand: brand.isEmpty ? nil : brand,
            barcode: code,
            per100: Per100(
                kcal: energy.rounded(),
                p: r1(number(n["proteins_100g"]) ?? 0),
                c: r1(number(n["carbohydrates_100g"]) ?? 0),
                f: r1(number(n["fat_100g"]) ?? 0)
            ),
            serving: serving,
            source: "off"
        )
    }

    static func lookup(barcode: String) async throws -> BarcodeResult? {
        let clean = barcode.filter { $0.isNumber }
        guard !clean.isEmpty,
              let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(clean).json?fields=\(fields)") else { return nil }
        let object = try await fetchJSON(url)
        guard (number(object["status"]) ?? 0) == 1, var product = object["product"] as? [String: Any] else { return nil }
        if product["code"] == nil { product["code"] = clean }
        return BarcodeResult(food: normalize(product), name: product["product_name"] as? String)
    }

    static func search(_ query: String) async throws -> [Food] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2, let encoded = q.addingPercentEncoding(withAllowedCharacters: queryAllowed) else { return [] }

        // 1. Snelle zoekdienst
        if let url = URL(string: "https://search.openfoodfacts.org/search?q=\(encoded)&page_size=25&langs=nl,en&fields=\(fields)"),
           let object = try? await fetchJSON(url) {
            let list = (object["hits"] as? [[String: Any]]) ?? (object["products"] as? [[String: Any]]) ?? []
            let foods = unique(list.compactMap { normalize($0) })
            if !foods.isEmpty { return foods }
        }
        // 2. Klassieke zoek-API
        guard let url = URL(string: "https://world.openfoodfacts.org/cgi/search.pl?search_terms=\(encoded)&search_simple=1&action=process&json=1&page_size=25&lc=nl&fields=\(fields)") else { return [] }
        let object = try await fetchJSON(url)
        let list = (object["products"] as? [[String: Any]]) ?? []
        return unique(list.compactMap { normalize($0) })
    }

    private static func unique(_ foods: [Food]) -> [Food] {
        var seen = Set<String>()
        return foods.filter { seen.insert($0.id).inserted }
    }
}
