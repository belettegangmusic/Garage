import SwiftUI
import SceneKit
import Vision
import CoreImage
import UniformTypeIdentifiers

struct ShowroomView: View {
    @Environment(Store.self) private var store
    @State private var choix: UUID?
    @State private var edited: Car?
    @State private var importer = false
    @State private var porte = false

    var body: some View {
        ZStack {
            DecorGarage()
            if store.cars.isEmpty {
                Button("Garer ma première voiture") { edited = Car() }
                    .buttonStyle(.glassProminent).controlSize(.large)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(store.cars) { car in
                            page(car)
                                .containerRelativeFrame(.horizontal)
                                .scrollTransition { v, p in
                                    v.scaleEffect(p.isIdentity ? 1 : 0.75).opacity(p.isIdentity ? 1 : 0.2)
                                }
                        }
                    }.scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $choix)
                .scrollIndicators(.hidden)
            }
            GeometryReader { g in
                VStack(spacing: 2) {
                    ForEach(0..<16, id: \.self) { _ in
                        Rectangle().fill(LinearGradient(colors: [Color(white: 0.35), Color(white: 0.12)], startPoint: .top, endPoint: .bottom))
                    }
                }
                .offset(y: porte ? -g.size.height * 1.2 : 0)
            }
            .ignoresSafeArea().allowsHitTesting(false)
        }
        .overlay(alignment: .topTrailing) {
            Button("Ajouter", systemImage: "plus") { edited = Car() }
                .labelStyle(.iconOnly).buttonStyle(.glass).controlSize(.large).padding()
        }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: choix)
        .onAppear { withAnimation(.easeInOut(duration: 1.5).delay(0.2)) { porte = true } }
        .sheet(item: $edited) { EditView(car: $0) }
        .fileImporter(isPresented: $importer, allowedContentTypes: [.usdz]) { res in
            guard let u = try? res.get(), u.startAccessingSecurityScopedResource(),
                  var car = store.cars.first(where: { $0.id == choix }) ?? store.cars.first else { return }
            defer { u.stopAccessingSecurityScopedResource() }
            let nom = "\(UUID().uuidString).usdz"
            if (try? FileManager.default.copyItem(at: u, to: URL.documentsDirectory.appending(path: nom))) != nil {
                car.modele3D = nom
                store.upsert(car)
            }
        }
    }

    private func page(_ car: Car) -> some View {
        VStack(spacing: 14) {
            if let nom = car.modele3D {
                Modele3D(nom: nom).id(nom)
            } else {
                Vitrine(photo: car.photo)
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("\(car.marque) \(car.modele)").font(.title.bold())
                Text([car.annee, car.puissance.isEmpty ? "" : "\(car.puissance) ch", car.carburant,
                      car.km.isEmpty ? "" : "\(car.km) km"].filter { !$0.isEmpty }.joined(separator: "  ·  "))
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Fiche", systemImage: "info.circle") { edited = car }
                    Button("Modèle 3D", systemImage: "cube") { choix = car.id; importer = true }
                    if car.modele3D != nil {
                        Button("Photo", systemImage: "photo") {
                            var c = car; c.modele3D = nil; store.upsert(c)
                        }
                    }
                }.buttonStyle(.glass)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .glassEffect(.regular, in: .rect(cornerRadius: 32))
        }
        .padding()
    }
}

struct Vitrine: View {
    let photo: Data?
    @State private var image: UIImage?
    @State private var angle = 0.0
    @State private var arrive = false

    var body: some View {
        ZStack {
            Ellipse().fill(RadialGradient(colors: [.white.opacity(0.3), .clear], center: .center, startRadius: 0, endRadius: 280))
                .frame(height: 130).offset(y: 90)
            if let image {
                VStack(spacing: 0) {
                    voiture(image)
                    voiture(image).scaleEffect(y: -1).opacity(0.25)
                        .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .center))
                }
                .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                .scaleEffect(arrive ? 1 : 0.5)
                .opacity(arrive ? 1 : 0)
            } else {
                ContentUnavailableView("Pas encore de photo", systemImage: "camera",
                    description: Text("Ajoute une photo nette de la voiture entière dans sa fiche."))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(.rect)
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.2).sequenced(before: DragGesture())
            .onChanged { v in
                if case .second(true, let d?) = v { angle = max(-25, min(25, d.translation.width / 8)) }
            }
            .onEnded { _ in withAnimation(.bouncy) { angle = 0 } })
        .task(id: photo) {
            arrive = false
            guard let photo else { image = nil; return }
            image = await Task.detached { detourer(photo) }.value
            withAnimation(.spring(duration: 1.1, bounce: 0.3)) { arrive = true }
        }
    }

    private func voiture(_ i: UIImage) -> some View {
        Image(uiImage: i).resizable().scaledToFit().frame(maxHeight: 300)
    }
}

func detourer(_ data: Data) -> UIImage? {
    guard let source = UIImage(data: data), let cg = source.cgImage else { return nil }
    let demande = VNGenerateForegroundInstanceMaskRequest()
    let handler = VNImageRequestHandler(cgImage: cg)
    do {
        try handler.perform([demande])
        guard let r = demande.results?.first else { return source }
        let tampon = try r.generateMaskedImage(ofInstances: r.allInstances, from: handler, croppedToInstancesExtent: true)
        let ci = CIImage(cvPixelBuffer: tampon)
        guard let sortie = CIContext().createCGImage(ci, from: ci.extent) else { return source }
        return UIImage(cgImage: sortie)
    } catch { return source }
}

struct Modele3D: View {
    let nom: String
    @State private var scene: SCNScene?

    var body: some View {
        Group {
            if let scene {
                SceneView(scene: scene, options: [.allowsCameraControl, .autoenablesDefaultLighting], antialiasingMode: .multisampling4X)
            } else { ProgressView() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { scene = charger() }
    }

    private func charger() -> SCNScene? {
        guard let brut = try? SCNScene(url: URL.documentsDirectory.appending(path: nom)) else { return nil }
        let objet = SCNNode()
        for n in brut.rootNode.childNodes { objet.addChildNode(n) }
        let (a, b) = objet.boundingBox
        let echelle = 4 / max(b.x - a.x, b.y - a.y, b.z - a.z, 0.001)
        objet.scale = SCNVector3(echelle, echelle, echelle)
        objet.position = SCNVector3(-(a.x + b.x) / 2 * echelle, -(a.y + b.y) / 2 * echelle, -(a.z + b.z) / 2 * echelle)
        let tour = SCNNode()
        tour.addChildNode(objet)
        tour.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 20)))
        let scene = SCNScene()
        scene.rootNode.addChildNode(tour)
        scene.background.contents = UIColor.clear
        scene.lightingEnvironment.contents = UIGraphicsImageRenderer(size: CGSize(width: 512, height: 256)).image { c in
            UIColor.darkGray.setFill(); c.fill(CGRect(x: 0, y: 0, width: 512, height: 256))
            UIColor.white.setFill()
            for x in stride(from: 30, to: 512, by: 130) { c.fill(CGRect(x: x, y: 30, width: 60, height: 70)) }
        }
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.wantsHDR = true
        camera.position = SCNVector3(0, 1.2, 7)
        camera.eulerAngles.x = -0.17
        scene.rootNode.addChildNode(camera)
        return scene
    }
}

struct DecorGarage: View {
    var body: some View {
        GeometryReader { g in
            VStack(spacing: 0) {
                LinearGradient(colors: [Color(white: 0.07), Color(white: 0.16)], startPoint: .top, endPoint: .bottom)
                    .overlay(alignment: .top) {
                        Capsule().fill(.white).frame(width: g.size.width * 0.5, height: 6)
                            .shadow(color: .white, radius: 30).padding(.top, 70)
                    }
                    .frame(height: g.size.height * 0.55)
                LinearGradient(colors: [Color(white: 0.24), Color(white: 0.05)], startPoint: .top, endPoint: .bottom)
                    .overlay(alignment: .top) { Color.white.opacity(0.15).frame(height: 1) }
            }
        }
        .ignoresSafeArea()
    }
}
