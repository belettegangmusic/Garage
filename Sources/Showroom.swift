import SwiftUI

struct ShowroomView: View {
    @Environment(Store.self) private var store
    @State private var edited: Car?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 24) {
                    ForEach(store.cars) { car in
                        Button { edited = car } label: { Affiche(car: car) }
                            .buttonStyle(.plain)
                            .scrollTransition { v, p in
                                v.scaleEffect(p.isIdentity ? 1 : 0.93).opacity(p.isIdentity ? 1 : 0.6)
                            }
                    }
                }
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
                .padding()
            }
            .overlay {
                if store.cars.isEmpty {
                    ContentUnavailableView("Garage vide", systemImage: "door.garage.closed",
                        description: Text("Touche + pour ajouter une voiture."))
                }
            }
            .navigationTitle("Garage")
            .toolbar { Button("Ajouter", systemImage: "plus") { edited = Car() } }
            .sheet(item: $edited) { EditView(car: $0) }
        }
    }
}

struct Affiche: View {
    let car: Car

    var body: some View {
        Color(.secondarySystemBackground)
            .aspectRatio(4 / 3, contentMode: .fit)
            .overlay {
                if let d = car.photo, let img = UIImage(data: d) {
                    Image(uiImage: img).resizable().scaledToFill()
                } else {
                    Image(systemName: "car.fill").font(.system(size: 60)).foregroundStyle(.secondary)
                }
            }
            .overlay(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(car.marque) \(car.modele)").font(.title2.bold())
                    Text([car.annee, car.puissance.isEmpty ? "" : "\(car.puissance) ch", car.carburant,
                          car.km.isEmpty ? "" : "\(car.km) km"].filter { !$0.isEmpty }.joined(separator: "  ·  "))
                        .font(.subheadline)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                .padding(10)
            }
            .clipShape(.rect(cornerRadius: 34))
            .contentShape(.rect(cornerRadius: 34))
            .shadow(color: .black.opacity(0.2), radius: 18, y: 10)
    }
}
