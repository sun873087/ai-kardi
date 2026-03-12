import SwiftUI
import MapKit

struct NearbyRestaurantView: View {

    let keywords: [String]

    @State private var service = NearbyRestaurantService()

    var body: some View {
        NavigationStack {
            Group {
                if service.isLoading {
                    ProgressView("搜尋附近餐廳中...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error = service.errorMessage {
                    ContentUnavailableView {
                        Label("搜尋失敗", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(error)
                    } actions: {
                        Button("重試") {
                            Task { await service.searchNearby(keywords: keywords) }
                        }
                    }
                } else if service.restaurants.isEmpty {
                    ContentUnavailableView(
                        "附近沒有找到餐廳",
                        systemImage: "mappin.slash",
                        description: Text("試試擴大搜尋範圍或稍後再試")
                    )
                } else {
                    List(service.restaurants) { restaurant in
                        Button {
                            service.openInMaps(restaurant)
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(restaurant.name)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                        .foregroundStyle(.primary)
                                    Text(restaurant.address)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 4) {
                                    Text(formatDistance(restaurant.distance))
                                        .font(.caption)
                                        .foregroundStyle(.orange)
                                    Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                                        .font(.caption)
                                        .foregroundStyle(.blue)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("附近餐廳")
            .navigationBarTitleDisplayMode(.inline)
        }
        .task {
            await service.searchNearby(keywords: keywords)
        }
    }

    private func formatDistance(_ meters: CLLocationDistance) -> String {
        if meters < 1000 {
            return "\(Int(meters))m"
        } else {
            return String(format: "%.1fkm", meters / 1000)
        }
    }
}
