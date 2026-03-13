import Foundation
import CoreLocation
import MapKit
import Observation

// MARK: - NearbyRestaurant

struct NearbyRestaurant: Identifiable {
    let id = UUID()
    let name: String
    let address: String
    let distance: CLLocationDistance
    let coordinate: CLLocationCoordinate2D
    let mapItem: MKMapItem
}

// MARK: - NearbyRestaurantService

@Observable
final class NearbyRestaurantService: NSObject, CLLocationManagerDelegate {

    var restaurants: [NearbyRestaurant] = []
    var isLoading = false
    var errorMessage: String?

    private let locationManager = CLLocationManager()
    private var locationContinuation: CheckedContinuation<CLLocation, Error>?

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    // MARK: - Public

    func searchNearby(keywords: [String]) async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        restaurants = []

        do {
            let location = try await requestLocation()
            var allResults: [NearbyRestaurant] = []
            var seenNames: Set<String> = []

            for keyword in keywords {
                let query = "\(keyword)餐廳"
                let results = try await search(query: query, near: location)
                for restaurant in results {
                    if seenNames.insert(restaurant.name).inserted {
                        allResults.append(restaurant)
                    }
                }
            }

            restaurants = allResults.sorted { $0.distance < $1.distance }
        } catch {
            errorMessage = String(localized: "搜尋失敗：\(error.localizedDescription)")
        }

        isLoading = false
    }

    func openInMaps(_ restaurant: NearbyRestaurant) {
        let launchOptions: [String: Any] = [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking
        ]
        restaurant.mapItem.openInMaps(launchOptions: launchOptions)
    }

    // MARK: - Search

    private func search(query: String, near location: CLLocation) async throws -> [NearbyRestaurant] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.region = MKCoordinateRegion(
            center: location.coordinate,
            latitudinalMeters: 2000,
            longitudinalMeters: 2000
        )

        let search = MKLocalSearch(request: request)
        let response = try await search.start()

        return response.mapItems.compactMap { item in
            guard let name = item.name else { return nil }
            let itemLocation = item.placemark.location ?? CLLocation(
                latitude: item.placemark.coordinate.latitude,
                longitude: item.placemark.coordinate.longitude
            )
            let distance = location.distance(from: itemLocation)
            let address = [
                item.placemark.locality,
                item.placemark.thoroughfare,
                item.placemark.subThoroughfare
            ].compactMap { $0 }.joined()

            return NearbyRestaurant(
                name: name,
                address: address.isEmpty ? "地址未知" : address,
                distance: distance,
                coordinate: item.placemark.coordinate,
                mapItem: item
            )
        }
    }

    // MARK: - Location

    private func requestLocation() async throws -> CLLocation {
        let status = locationManager.authorizationStatus
        if status == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
            try await Task.sleep(for: .seconds(1))
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.locationContinuation = continuation
            locationManager.requestLocation()
        }
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let location = locations.first {
            locationContinuation?.resume(returning: location)
            locationContinuation = nil
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        locationContinuation?.resume(throwing: error)
        locationContinuation = nil
    }

    // MARK: - Keyword Extraction

    static func extractSearchKeywords(from text: String) -> [String] {
        let pattern = #"<!--\s*SEARCH:\s*(.+?)\s*-->"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else {
            return ["餐廳"]
        }
        let keywords = text[range]
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return keywords.isEmpty ? ["餐廳"] : keywords
    }
}
