import SwiftUI
import PhotosUI

struct Car: Identifiable, Codable {
    var id = UUID()
    var marque = "", modele = "", annee = "", puissance = "", carburant = ""
    var km = "", couleur = "", plaque = "", notes = ""
    var favori = false
    var photo: Data?
    var style: String?
    var modele3D: String?
}

@Observable final class Store {
    private let url = URL.documentsDirectory.appending(path: "garage.json")
    var cars: [Car] = [] {
        didSet { try? JSONEncoder().encode(cars).write(to: url, options: .atomic) }
    }
    init() {
        if let d = try? Data(contentsOf: url),
           let c = try? JSONDecoder().decode([Car].self, from: d) { cars = c }
    }
    func upsert(_ car: Car) {
        if let i = cars.firstIndex(where: { $0.id == car.id }) { cars[i] = car }
        else { cars.insert(car, at: 0) }
    }
}

@main struct GarageApp: App {
    @State private var store = Store()
    var body: some Scene {
        WindowGroup {
            TabView {
                Tab("Garage", systemImage: "door.garage.closed") { ShowroomView() }
                Tab("Liste", systemImage: "square.grid.2x2.fill") { GarageView(favOnly: false) }
                Tab("Favorites", systemImage: "star.fill") { GarageView(favOnly: true) }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
            .environment(store)
        }
    }
}

struct GarageView: View {
    @Environment(Store.self) private var store
    let favOnly: Bool
    @State private var query = ""
    @State private var edited: Car?

    private var cars: [Car] {
        store.cars.filter {
            (!favOnly || $0.favori) &&
            (query.isEmpty || "\($0.marque) \($0.modele) \($0.plaque)".localizedStandardContains(query))
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 16)], spacing: 16) {
                    ForEach(cars) { car in
                        Button { edited = car } label: { CarCard(car: car) }
                            .buttonStyle(.plain)
                            .transition(.scale.combined(with: .opacity))
                            .scrollTransition { view, phase in
                                view.scaleEffect(phase.isIdentity ? 1 : 0.92)
                            }
                    }
                }
                .padding()
                .animation(.bouncy, value: cars.map(\.id))
            }
            .overlay {
                if cars.isEmpty {
                    ContentUnavailableView("Aucune voiture", systemImage: "car.side",
                        description: Text("Touche + pour en ajouter une."))
                }
            }
            .navigationTitle(favOnly ? "Favorites" : "Voitures")
            .searchable(text: $query)
            .toolbar {
                Button("Ajouter", systemImage: "plus") { edited = Car() }
            }
            .sheet(item: $edited) { EditView(car: $0) }
        }
    }
}

struct CarCard: View {
    let car: Car
    var body: some View {
        Color.blue.opacity(0.25)
            .frame(height: 220)
            .overlay {
                if let d = car.photo, let img = UIImage(data: d) {
                    Image(uiImage: img).resizable().scaledToFill()
                } else {
                    Image(systemName: "car.side.fill").font(.system(size: 70))
                }
            }
            .overlay(alignment: .bottom) {
                VStack(alignment: .leading) {
                    Text("\(car.favori ? "★ " : "")\(car.marque) \(car.modele)").font(.headline)
                    Text([car.annee, car.puissance.isEmpty ? "" : "\(car.puissance) ch", car.carburant]
                        .filter { !$0.isEmpty }.joined(separator: ", "))
                        .font(.subheadline)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
                .padding(8)
            }
            .clipShape(.rect(cornerRadius: 28))
            .contentShape(.rect(cornerRadius: 28))
    }
}

struct EditView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var car: Car
    @State private var item: PhotosPickerItem?
    @State private var confirm = false

    var body: some View {
        NavigationStack {
            Form {
                PhotosPicker(car.photo == nil ? "Ajouter une photo" : "Changer la photo",
                             selection: $item, matching: .images)
                Section {
                    field("Marque", $car.marque)
                    field("Modèle", $car.modele)
                    field("Année", $car.annee)
                    field("Puissance (ch)", $car.puissance)
                    field("Carburant", $car.carburant)
                    field("Kilométrage", $car.km)
                    field("Couleur", $car.couleur)
                    Picker("Silhouette 3D", selection: Binding(get: { car.style ?? "Berline" }, set: { car.style = $0 })) {
                        ForEach(["Berline", "Citadine", "SUV", "Sportive"], id: \.self) { Text($0) }
                    }
                    field("Immatriculation", $car.plaque)
                    TextField("Notes", text: $car.notes, axis: .vertical)
                    Toggle("Favorite", isOn: $car.favori)
                }
                if store.cars.contains(where: { $0.id == car.id }) {
                    Button("Supprimer", role: .destructive) { confirm = true }
                        .confirmationDialog("Supprimer cette voiture ?", isPresented: $confirm) {
                            Button("Supprimer", role: .destructive) {
                                store.cars.removeAll { $0.id == car.id }
                                dismiss()
                            }
                        }
                }
            }
            .navigationTitle("Fiche voiture")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { store.upsert(car); dismiss() }
                }
            }
            .task(id: item) {
                guard let data = try? await item?.loadTransferable(type: Data.self),
                      let img = UIImage(data: data) else { return }
                let r = min(1, 1200 / img.size.width)
                let size = CGSize(width: img.size.width * r, height: img.size.height * r)
                car.photo = img.preparingThumbnail(of: size)?.jpegData(compressionQuality: 0.8)
            }
        }
    }

    private func field(_ name: String, _ text: Binding<String>) -> some View {
        LabeledContent(name) { TextField("", text: text).multilineTextAlignment(.trailing) }
    }
}
