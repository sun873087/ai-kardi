import Foundation
import CoreLocation
import Observation

// MARK: - Weather Data

struct WeatherData {
    let temperature: Double          // 攝氏溫度
    let apparentTemperature: Double  // 體感溫度
    let humidity: Int                // 相對濕度 %
    let weatherCode: Int             // WMO 天氣代碼
    let windSpeed: Double            // 風速 km/h
    let uvIndex: Double              // UV 指數
    let locationName: String         // 地點名稱

    /// WMO 天氣代碼轉中文描述
    var conditionText: String {
        switch weatherCode {
        case 0: return String(localized: "晴天")
        case 1: return String(localized: "大致晴朗")
        case 2: return String(localized: "局部多雲")
        case 3: return String(localized: "陰天")
        case 45, 48: return String(localized: "霧")
        case 51, 53, 55: return String(localized: "毛毛雨")
        case 56, 57: return String(localized: "凍毛毛雨")
        case 61, 63, 65: return String(localized: "雨")
        case 66, 67: return String(localized: "凍雨")
        case 71, 73, 75: return String(localized: "雪")
        case 77: return String(localized: "雪粒")
        case 80, 81, 82: return String(localized: "陣雨")
        case 85, 86: return String(localized: "陣雪")
        case 95: return String(localized: "雷暴")
        case 96, 99: return String(localized: "雷暴伴冰雹")
        default: return String(localized: "未知")
        }
    }

    /// WMO 天氣代碼轉 SF Symbol
    var symbolName: String {
        switch weatherCode {
        case 0: return "sun.max.fill"
        case 1: return "sun.min.fill"
        case 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55, 56, 57: return "cloud.drizzle.fill"
        case 61, 63, 65, 66, 67: return "cloud.rain.fill"
        case 71, 73, 75, 77: return "cloud.snow.fill"
        case 80, 81, 82: return "cloud.heavyrain.fill"
        case 85, 86: return "cloud.snow.fill"
        case 95, 96, 99: return "cloud.bolt.rain.fill"
        default: return "questionmark.circle"
        }
    }
}

// MARK: - WeatherService

@Observable
final class WeatherService: NSObject, CLLocationManagerDelegate {

    var currentWeather: WeatherData?
    var isLoading = false
    var errorMessage: String?

    private let locationManager = CLLocationManager()
    private var locationContinuation: CheckedContinuation<CLLocation, Error>?

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    // MARK: - Public

    func fetchWeather() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        do {
            let location = try await requestLocation()
            let locationName = await reverseGeocode(location)
            let weather = try await fetchFromOpenMeteo(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                locationName: locationName
            )
            currentWeather = weather
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    // MARK: - Location

    private func requestLocation() async throws -> CLLocation {
        let status = locationManager.authorizationStatus
        if status == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
            // 等待授權狀態更新後再請求位置
            try await Task.sleep(for: .seconds(1))
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.locationContinuation = continuation
            locationManager.requestLocation()
        }
    }

    private func reverseGeocode(_ location: CLLocation) async -> String {
        let geocoder = CLGeocoder()
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            if let placemark = placemarks.first {
                return placemark.locality ?? placemark.administrativeArea ?? "未知地點"
            }
        } catch {}
        return String(localized: "未知地點")
    }

    // MARK: - Open-Meteo API

    private func fetchFromOpenMeteo(latitude: Double, longitude: Double, locationName: String) async throws -> WeatherData {
        let urlString = "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,uv_index&timezone=auto"

        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }

        let (data, _) = try await URLSession.shared.data(from: url)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        guard let current = json?["current"] as? [String: Any] else {
            throw URLError(.cannotParseResponse)
        }

        return WeatherData(
            temperature: current["temperature_2m"] as? Double ?? 0,
            apparentTemperature: current["apparent_temperature"] as? Double ?? 0,
            humidity: current["relative_humidity_2m"] as? Int ?? 0,
            weatherCode: current["weather_code"] as? Int ?? 0,
            windSpeed: current["wind_speed_10m"] as? Double ?? 0,
            uvIndex: current["uv_index"] as? Double ?? 0,
            locationName: locationName
        )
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
}
