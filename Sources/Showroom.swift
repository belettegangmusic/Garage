import SwiftUI
import SceneKit

struct ShowroomView: View {
    @Environment(Store.self) private var store
    @State private var choix: UUID?
    @State private var edited: Car?
    @State private var scene = SCNScene()
    @State private var phares = false
    @State private var porte = false
    @Namespace private var glass

    private var car: Car? { store.cars.first { $0.id == choix } ?? store.cars.first }
    private var signature: String { "\(car?.id.uuidString ?? "")\(car?.couleur ?? "")\(car?.style ?? "")" }

    var body: some View {
        ZStack {
            SceneView(scene: scene, options: [.allowsCameraControl])
                .ignoresSafeArea()
            VStack(spacing: 12) {
                HStack {
                    Text("Voitures").font(.largeTitle.bold())
                    Spacer()
                    Button("Ajouter", systemImage: "plus") { edited = Car() }
                        .labelStyle(.iconOnly).buttonStyle(.glass).controlSize(.large)
                }
                Spacer()
                if let car { fiche(car) } else {
                    Button("Garer ma première voiture") { edited = Car() }
                        .buttonStyle(.glassProminent).controlSize(.large)
                }
            }
            .padding()
            rideau
        }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.impact, trigger: phares)
        .sensoryFeedback(.selection, trigger: choix)
        .onChange(of: signature, initial: true) { scene = construire(car, phares: phares) }
        .onAppear { withAnimation(.easeInOut(duration: 1.6).delay(0.3)) { porte = true } }
        .sheet(item: $edited) { EditView(car: $0) }
    }

    private var rideau: some View {
        GeometryReader { g in
            VStack(spacing: 3) {
                ForEach(0..<14, id: \.self) { _ in
                    Rectangle().fill(LinearGradient(colors: [.gray, Color(white: 0.25)], startPoint: .top, endPoint: .bottom))
                }
            }
            .background(.black)
            .offset(y: porte ? -g.size.height * 1.2 : 0)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func fiche(_ car: Car) -> some View {
        VStack(spacing: 12) {
            GlassEffectContainer {
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(car.marque) \(car.modele)").font(.title2.bold()).contentTransition(.numericText())
                    HStack {
                        puce("calendar", car.annee)
                        puce("bolt.fill", car.puissance.isEmpty ? "" : "\(car.puissance) ch")
                        puce("fuelpump.fill", car.carburant)
                        puce("gauge", car.km.isEmpty ? "" : "\(car.km) km")
                    }
                    HStack {
                        Button(phares ? "Éteindre" : "Phares", systemImage: "headlight.high.beam.fill") {
                            phares.toggle()
                            allumer(scene, phares)
                        }
                        Button("Fiche", systemImage: "info.circle") { edited = car }
                    }
                    .buttonStyle(.glass)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .glassEffect(.regular, in: .rect(cornerRadius: 28))
            }
            ScrollView(.horizontal) {
                HStack {
                    ForEach(store.cars) { c in
                        Button(c.modele.isEmpty ? c.marque : c.modele) {
                            withAnimation(.bouncy) { choix = c.id }
                        }
                        .buttonStyle(.glass)
                        .scaleEffect(c.id == car.id ? 1.08 : 0.95)
                        .padding(4)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    @ViewBuilder private func puce(_ icone: String, _ texte: String) -> some View {
        if !texte.isEmpty { Label(texte, systemImage: icone).font(.footnote).lineLimit(1) }
    }
}

private func matiere(_ couleur: UIColor, metal: CGFloat = 0.3, eclat: UIColor? = nil) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = .physicallyBased
    m.diffuse.contents = couleur
    m.metalness.contents = metal
    m.roughness.contents = 0.3
    if let eclat { m.emission.contents = eclat }
    return m
}

private func noeud(_ g: SCNGeometry, _ m: SCNMaterial, _ x: Float, _ y: Float, _ z: Float) -> SCNNode {
    g.materials = [m]
    let n = SCNNode(geometry: g)
    n.position = SCNVector3(x, y, z)
    return n
}

private func teinte(_ nom: String) -> UIColor {
    let t = nom.lowercased()
    let table: [(String, UIColor)] = [("rouge", .systemRed), ("bleu", .systemBlue), ("noir", UIColor(white: 0.06, alpha: 1)),
        ("blanc", .white), ("gris", .gray), ("argent", .lightGray), ("vert", .systemGreen), ("jaune", .systemYellow),
        ("orange", .systemOrange), ("violet", .systemPurple), ("rose", .systemPink), ("marron", .brown)]
    return table.first { t.contains($0.0) }?.1 ?? .systemTeal
}

private func profil(_ pts: [(CGFloat, CGFloat)], depth: CGFloat, chamfer: CGFloat) -> SCNShape {
    let p = UIBezierPath()
    p.move(to: CGPoint(x: pts[0].0, y: pts[0].1))
    for q in pts.dropFirst() { p.addLine(to: CGPoint(x: q.0, y: q.1)) }
    p.close()
    let s = SCNShape(path: p, extrusionDepth: depth)
    s.chamferRadius = chamfer
    return s
}

private func construire(_ car: Car?, phares: Bool) -> SCNScene {
    let scene = SCNScene()
    scene.background.contents = UIColor(red: 0.03, green: 0.04, blue: 0.08, alpha: 1)
    let racine = scene.rootNode

    let sol = SCNFloor()
    sol.reflectivity = 0.25
    racine.addChildNode(noeud(sol, matiere(UIColor(white: 0.08, alpha: 1)), 0, 0, 0))
    for i in -3...3 {
        racine.addChildNode(noeud(SCNBox(width: 0.08, height: 3.4, length: 0.08, chamferRadius: 0.04),
            matiere(.black, eclat: i % 2 == 0 ? .cyan : .systemPurple), Float(i) * 1.6, 1.8, -4.5))
    }

    let ambiance = SCNNode()
    ambiance.light = SCNLight()
    ambiance.light?.type = .ambient
    ambiance.light?.intensity = 350
    racine.addChildNode(ambiance)
    for x: Float in [-4, 4] {
        let l = SCNNode()
        l.light = SCNLight()
        l.light?.type = .omni
        l.light?.intensity = 900
        l.position = SCNVector3(x, 5, 4)
        racine.addChildNode(l)
    }

    let cible = SCNNode()
    cible.position = SCNVector3(0, 0.4, 0)
    racine.addChildNode(cible)
    let camera = SCNNode()
    camera.camera = SCNCamera()
    camera.camera?.fieldOfView = 46
    camera.camera?.projectionDirection = .horizontal
    camera.camera?.wantsHDR = true
    camera.camera?.bloomIntensity = 0.7
    camera.position = SCNVector3(0, 3, 8.5)
    camera.constraints = [SCNLookAtConstraint(target: cible)]
    racine.addChildNode(camera)

    let plateau = noeud(SCNCylinder(radius: 2.9, height: 0.12), matiere(UIColor(white: 0.14, alpha: 1), metal: 0.8), 0, 0.06, 0)
    racine.addChildNode(plateau)
    racine.addChildNode(noeud(SCNTorus(ringRadius: 2.9, pipeRadius: 0.03), matiere(.black, eclat: .cyan), 0, 0.12, 0))
    guard let car else { return scene }

    let auto = SCNNode()
    let style = car.style ?? "Berline"
    let toit: CGFloat = style == "SUV" ? 1.75 : (style == "Sportive" ? 1.25 : 1.5)
    let arriere: CGFloat = style == "Berline" ? -1.2 : (style == "Sportive" ? -0.8 : -1.85)
    let caisse = profil([(-2.2, 0.35), (2.15, 0.35), (2.25, 0.75), (1.9, 0.95), (-2.15, 1.05)], depth: 1.7, chamfer: 0.15)
    auto.addChildNode(noeud(caisse, matiere(teinte(car.couleur), metal: 0.6), 0, 0, 0))
    let vitres = profil([(arriere - 0.3, 0.95), (1.05, 0.95), (0.35, toit), (arriere, toit)], depth: 1.5, chamfer: 0.08)
    auto.addChildNode(noeud(vitres, matiere(UIColor(red: 0.1, green: 0.16, blue: 0.24, alpha: 1), metal: 0.9), 0, 0, 0))
    auto.addChildNode(noeud(SCNBox(width: 0.35 - arriere, height: 0.08, length: 1.55, chamferRadius: 0.04),
        matiere(teinte(car.couleur), metal: 0.6), Float(arriere + 0.35) / 2, Float(toit), 0))

    for x: Float in [-1.4, 1.4] {
        for z: Float in [-0.86, 0.86] {
            let roue = SCNNode()
            roue.position = SCNVector3(x, 0.44, z)
            let pneu = noeud(SCNCylinder(radius: 0.44, height: 0.3), matiere(.black, metal: 0), 0, 0, 0)
            pneu.eulerAngles.x = .pi / 2
            roue.addChildNode(pneu)
            for k in 0..<3 {
                let rayon = noeud(SCNBox(width: 0.5, height: 0.07, length: 0.34, chamferRadius: 0.02), matiere(.lightGray, metal: 1), 0, 0, 0)
                rayon.eulerAngles.z = Float(k) * .pi / 3
                roue.addChildNode(rayon)
            }
            roue.runAction(.rotateBy(x: 0, y: 0, z: -.pi * 8, duration: 1.4))
            auto.addChildNode(roue)
        }
    }
    for z: Float in [-0.55, 0.55] {
        let feu = noeud(SCNBox(width: 0.08, height: 0.14, length: 0.35, chamferRadius: 0.04), matiere(.white), 2.22, 0.73, z)
        feu.name = "phare"
        auto.addChildNode(feu)
        auto.addChildNode(noeud(SCNBox(width: 0.08, height: 0.14, length: 0.35, chamferRadius: 0.04), matiere(.red, eclat: .red), -2.2, 0.85, z))
    }

    auto.position = SCNVector3(-10, 0.1, 0)
    let arrivee = SCNAction.move(to: SCNVector3(0, 0.1, 0), duration: 1.4)
    arrivee.timingMode = .easeOut
    let tour = SCNNode()
    tour.addChildNode(auto)
    racine.addChildNode(tour)
    auto.runAction(.sequence([.wait(duration: 0.4), arrivee])) {
        tour.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 18)))
    }
    allumer(scene, phares)
    return scene
}

private func allumer(_ scene: SCNScene, _ oui: Bool) {
    for n in scene.rootNode.childNodes(passingTest: { n, _ in n.name == "phare" }) {
        n.geometry?.firstMaterial?.emission.contents = oui ? UIColor.white : UIColor.black
    }
}
