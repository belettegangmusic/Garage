import SwiftUI

struct ShowroomView: View {
    @Environment(Store.self) private var store
    @State private var choix: UUID?
    @State private var edited: Car?

    private var car: Car? { store.cars.first { $0.id == choix } ?? store.cars.first }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let car {
                    VStack(spacing: 20) {
                        photo(car)
                            .frame(maxWidth: .infinity, maxHeight: 420)
                            .clipShape(.rect(cornerRadius: 30))
                            .shadow(color: .black.opacity(0.45), radius: 30, y: 18)
                            .id(car.id)
                            .transition(.scale(scale: 0.92).combined(with: .opacity))
                        VStack(spacing: 4) {
                            Text(car.marque).font(.title3).foregroundStyle(.secondary)
                            Text(car.modele).font(.largeTitle.bold())
                        }
                        .contentTransition(.numericText())
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))], spacing: 12) {
                            tuile("calendar", "Année", car.annee)
                            tuile("bolt.fill", "Puissance (ch)", car.puissance)
                            tuile("fuelpump.fill", "Carburant", car.carburant)
                            tuile("gauge.with.needle", "Kilomètres", car.km)
                        }
                        Button("Voir la fiche") { edited = car }
                            .buttonStyle(.glassProminent).controlSize(.large)
                    }
                    .frame(maxWidth: 700)
                    .frame(maxWidth: .infinity)
                    .padding()
                }
            }
            .background { fond }
            .safeAreaInset(edge: .bottom) { if store.cars.count > 1 { vignettes } }
            .overlay {
                if car == nil {
                    ContentUnavailableView("Garage vide", systemImage: "door.garage.closed",
                        description: Text("Touche + pour ajouter une voiture."))
                }
            }
            .navigationTitle("Garage")
            .toolbar { Button("Ajouter", systemImage: "plus") { edited = Car() } }
            .sheet(item: $edited) { EditView(car: $0) }
        }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: choix)
    }

    @ViewBuilder private func photo(_ car: Car) -> some View {
        if let d = car.photo, let img = UIImage(data: d) {
            Image(uiImage: img).resizable().aspectRatio(img.size, contentMode: .fit)
        } else {
            Image(systemName: "car.fill").font(.system(size: 80))
                .frame(maxWidth: .infinity, minHeight: 260).background(.quaternary)
        }
    }

    private var fond: some View {
        Color.black
            .overlay {
                if let d = car?.photo, let img = UIImage(data: d) {
                    Image(uiImage: img).resizable().scaledToFill()
                        .blur(radius: 70).opacity(0.55)
                }
            }
            .clipped()
            .ignoresSafeArea()
    }

    private func tuile(_ icone: String, _ titre: String, _ valeur: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(titre, systemImage: icone).font(.caption).foregroundStyle(.secondary)
            Text(valeur.isEmpty ? "—" : valeur).font(.title3.bold()).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }

    private var vignettes: some View {
        ScrollView(.horizontal) {
            HStack {
                ForEach(store.cars) { c in
                    Button(c.modele.isEmpty ? c.marque : c.modele) {
                        withAnimation(.smooth) { choix = c.id }
                    }
                    .buttonStyle(.glass)
                    .opacity(c.id == car?.id ? 1 : 0.55)
                }
            }.padding(.horizontal)
        }
        .scrollIndicators(.hidden)
        .padding(.bottom, 8)
    }
}
