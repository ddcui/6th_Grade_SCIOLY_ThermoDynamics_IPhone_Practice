import SwiftUI

struct Event: Identifiable {
    let name: String
    let question: String
    let explanation: String
    let division: String?
    var id: String { name }

    /// The event whose study program is open, if it is one of the 2027 events.
    static func named(_ topic: Topic) -> Event? {
        groups.flatMap { $0.events }.first { $0.topic == topic }
    }

    init(_ name: String, _ question: String, _ explanation: String, division: String? = nil) {
        self.name = name
        self.question = question
        self.explanation = explanation
        self.division = division
    }

    var topic: Topic { Topic.event(name) }

    /// The event's artwork: one SF Symbol per event, so each topic is easy to tell apart.
    var symbol: String { Event.symbols[name] ?? "questionmark.circle" }

    static let symbols: [String: String] = [
        "Anatomy and Physiology": "heart.fill",
        "Botany": "leaf.fill",
        "Designer Genes": "staroflife.fill",
        "Disease Detectives": "cross.case.fill",
        "Heredity": "figure.2.and.child.holdinghands",
        "Water Quality": "drop.fill",
        "Astronomy": "moon.stars.fill",
        "Dynamic Planet": "globe.europe.africa.fill",
        "Meteorology": "cloud.bolt.rain.fill",
        "Remote Sensing": "antenna.radiowaves.left.and.right",
        "Rocks and Minerals": "mountain.2.fill",
        "Solar System": "sun.horizon.fill",
        "Chemistry Lab": "testtube.2",
        "Circuit Lab": "bolt.horizontal.fill",
        "Crime Busters": "magnifyingglass",
        "Food Science": "fork.knife",
        "Forensics": "touchid",
        "Hovercraft": "wind",
        "Protein Modeling": "point.3.connected.trianglepath.dotted",
        "Thermodynamics": "thermometer.medium",
        "Boomilever": "building.2.fill",
        "Elastic Launched Glider": "airplane",
        "Electric Vehicle": "car.fill",
        "Mission Possible": "flag.fill",
        "Roller Coaster": "tram.fill",
        "Scrambler": "gearshape.2.fill",
        "Wright Stuff": "paperplane.fill",
        "Codebusters": "lock.shield.fill",
        "Engineering CAD": "ruler.fill",
        "Experimental Design": "flask.fill",
        "Ping-Pong Parachute": "umbrella.fill",
        "Write It Do It": "pencil.and.list.clipboard",
    ]

    func resources(in division: String) -> URL {
        let slug = name.lowercased().replacingOccurrences(of: " ", with: "-")
        let suffix = ["Scrambler", "Chemistry Lab"].contains(name) ? "-0" : ""
        return URL(string: "https://www.soinc.org/\(slug)-\(division.lowercased())\(suffix)")!
    }

    // Short lesson shown above each quick check, matching the structure of the Thermodynamics page.
    static let lessons: [String: String] = [
        "Anatomy and Physiology": "The heart pumps blood through vessels to every part of the body. During exercise, muscles need more oxygen and make more carbon dioxide, so the heart beats faster and breathing speeds up.",
        "Botany": "Plants make food by photosynthesis, using light, water and carbon dioxide. Leaves have stomata, tiny openings that let carbon dioxide in and water vapor out.",
        "Designer Genes": "A gene is a segment of DNA. Genes carry instructions that cells use to build RNA and proteins, and those products shape many traits.",
        "Disease Detectives": "Epidemiologists count cases among people who were exposed to a source. The attack rate is the number who became ill divided by the number exposed, often written as a percentage.",
        "Heredity": "Alleles are versions of a gene. Each parent passes one allele to a child. A Punnett square shows the possible genotypes and how likely each one is.",
        "Water Quality": "Dissolved oxygen supports fish and other aquatic life. Warm water holds less oxygen, and microbes that break down dead organic matter use up dissolved oxygen as they respire.",
        "Astronomy": "Stars are so far away that astronomers measure distance in light-years. Light from a distant object takes time to arrive, so telescopes show objects as they were in the past.",
        "Dynamic Planet": "Earth’s outer layer is made of tectonic plates. At mid-ocean ridges, plates separate and new crust forms. At subduction zones, one plate sinks beneath another.",
        "Meteorology": "Air holds water vapor. When air cools, its relative humidity rises. At the dew point, air is saturated and water vapor can condense into clouds, fog or dew.",
        "Remote Sensing": "Satellites measure light reflected from Earth’s surface. Healthy plants reflect near-infrared light strongly, so sensors can tell vegetation, water and bare soil apart.",
        "Rocks and Minerals": "Minerals are identified by properties such as hardness, luster, streak and cleavage. On the Mohs scale, a harder mineral can scratch a softer one.",
        "Solar System": "Gravity keeps planets in orbit around the Sun. Planets farther from the Sun travel longer orbits and take longer to complete one revolution.",
        "Chemistry Lab": "Percent by mass is the mass of solute divided by the mass of the whole solution, times 100. Multiply the total mass by the percent, written as a decimal, to find the mass of solute.",
        "Circuit Lab": "Voltage pushes charge through a circuit, resistance opposes that flow, and current measures how much charge passes each second. Ohm’s law states that voltage equals current times resistance.",
        "Crime Busters": "Chromatography separates a mixture as a liquid carries its parts up a material such as paper. Parts that stick less travel farther, which forms a pattern of colored bands.",
        "Food Science": "Yeast is a living fungus that ferments sugars into carbon dioxide and alcohol. Gas bubbles trapped in the dough’s stretchy protein network make bread rise.",
        "Forensics": "Forensic scientists compare unknown evidence with known samples. Testing both under the same conditions helps show whether any difference is real or caused by the test itself.",
        "Hovercraft": "A hovercraft pushes air downward under its body. The high-pressure air cushion lifts the craft, so less of the hull touches the floor and friction is reduced.",
        "Protein Modeling": "A protein folds into a specific shape determined by its amino acid sequence. Attractions between amino acids and their surroundings help hold the folded shape in place.",
        "Thermodynamics": "Thermal energy moves from hotter objects to cooler ones by conduction, convection and radiation. Heat flow stops when both objects reach thermal equilibrium.",
        "Boomilever": "A boomilever is a beam supported at one end. A hanging load creates torque about the support, so the structure must resist bending. Triangular trusses carry forces through members in tension and compression.",
        "Elastic Launched Glider": "Stretched elastic stores elastic potential energy. When released, that energy becomes kinetic energy of the glider. Less friction and a smooth launch let more of the energy become motion.",
        "Electric Vehicle": "A wheel travels one circumference with each full turn when it does not slip. Gears change the relationship between motor speed and wheel speed, which affects how fast and how far the vehicle moves.",
        "Mission Possible": "Simple machines such as levers, pulleys and wheels and axles transfer force and motion. A lever’s mechanical advantage depends on where the fulcrum is placed.",
        "Roller Coaster": "As a ball rolls downhill, gravitational potential energy becomes kinetic energy. Friction and air resistance turn some mechanical energy into thermal energy.",
        "Scrambler": "Newton’s first law says an object keeps moving at the same velocity unless a net force acts on it. Impulse equals the change in momentum, so a longer stopping time reduces the average force.",
        "Wright Stuff": "Engineers repeat tests because results vary. Several trials with the same settings show the typical performance and how much it changes, which helps judge whether a change really helped.",
        "Codebusters": "Codes replace letters or symbols using a rule. Counting arrangements of distinct items uses multiplication: four items can be ordered in 4 × 3 × 2 × 1 = 24 ways.",
        "Engineering CAD": "Engineering drawings give dimensions such as diameter and radius. The radius is half the diameter, and the area of a circle is π times the radius squared.",
        "Experimental Design": "A fair experiment changes one independent variable, measures a dependent variable and keeps other conditions the same. Repeated trials reduce the effect of random error.",
        "Ping-Pong Parachute": "Air resistance grows with an object’s area and speed. When drag balances weight, the parachute stops speeding up and falls at a steady terminal velocity.",
        "Write It Do It": "Precise instructions name a reference point, a direction and a distance. Clear words let a partner carry out the task exactly as you intended."
    ]

    // 2027 national event lists, grouped in the order used by Science Olympiad.
    static let groups: [(title: String, icon: String, events: [Event])] = [
        ("Life, Personal & Social Science", "leaf", [
            Event("Anatomy and Physiology", "Why does your pulse speed up when you run?", "Working muscles use more oxygen. A faster heartbeat helps deliver oxygen-rich blood to them."),
            Event("Botany", "How does a leaf take in carbon dioxide?", "Tiny pores called stomata let gases move between the leaf and the air."),
            Event("Designer Genes", "What does a gene do?", "A gene is a stretch of DNA with instructions for making a functional RNA or a protein.", division: "C"),
            Event("Disease Detectives", "Of 20 campers who ate a snack, 5 got sick. What was the attack rate?", "Divide the number who got sick by the number exposed. Five out of 20 is 25%."),
            Event("Heredity", "Can two parents with the genotype Aa have an aa child?", "Yes. Each parent can pass on a. With equal chances and independent inheritance, the chance is ½ × ½ = ¼.", division: "B"),
            Event("Water Quality", "Why might oxygen levels drop after an algae bloom?", "When algae die, microbes break them down and use dissolved oxygen as they respire.")
        ]),
        ("Earth and Space Science", "globe.americas", [
            Event("Astronomy", "Why does light from a distant star show us the past?", "Light takes time to travel. Light arriving from a star 12 light-years away left it about 12 years ago.", division: "C"),
            Event("Dynamic Planet", "Where does new ocean crust form?", "At mid-ocean ridges, plates move apart and magma cools to form new crust."),
            Event("Meteorology", "What happens when moist air cools to its dew point?", "The air becomes saturated. Water vapor can condense into droplets on tiny particles.", division: "B"),
            Event("Remote Sensing", "How can a satellite tell healthy leaves from bare ground?", "Healthy leaves absorb much of the red light and strongly reflect near-infrared light. Sensors compare these signals."),
            Event("Rocks and Minerals", "What can you infer if one mineral scratches another?", "The mineral making the scratch is harder. Wipe away any powder to check for a real groove."),
            Event("Solar System", "Why does Mars take longer than Earth to orbit the Sun?", "Mars travels a longer path and moves more slowly on average because it orbits farther from the Sun.", division: "B")
        ]),
        ("Physical Science & Chemistry", "atom", [
            Event("Chemistry Lab", "How many grams of salt are in 100 g of a 5% salt solution by mass?", "Salt makes up five hundredths of the total mass. Multiply 100 g by 0.05 to get 5 g.", division: "C"),
            Event("Circuit Lab", "A 6 V battery is connected across a 3 Ω resistor. What current flows?", "Ohm’s law gives current = voltage ÷ resistance. Here 6 V ÷ 3 Ω = 2 A."),
            Event("Crime Busters", "What might several colors on a paper strip tell you about a black ink?", "The ink contains different dyes. Each travels a different distance as the liquid moves up the paper.", division: "B"),
            Event("Food Science", "Why does bread dough rise when yeast is active?", "Yeast breaks down sugars and releases carbon dioxide. Bubbles of gas expand inside the stretchy dough.", division: "B"),
            Event("Forensics", "Why compare an unknown sample with a known sample under the same conditions?", "A fair comparison helps you tell whether a difference comes from the samples or the test conditions.", division: "C"),
            Event("Hovercraft", "How does a hovercraft reduce friction with the floor?", "Air pressure under the craft supports its weight, reducing contact with the floor."),
            Event("Protein Modeling", "Why can changing one amino acid change how a protein works?", "The new amino acid may interact differently with water or its neighbors. That can change the protein’s shape.", division: "C"),
            Event("Thermodynamics", "Which way does heat flow between hot tea and a cool spoon?", "Energy flows from the hotter tea to the cooler spoon until they reach the same temperature.")
        ]),
        ("Technology & Engineering", "hammer", [
            Event("Boomilever", "Why is a load harder to support farther from the wall?", "The turning effect of a force grows with its distance from the pivot. Double the horizontal distance and the same hanging weight produces twice the torque."),
            Event("Elastic Launched Glider", "Where does a glider get energy at launch?", "Stretching the elastic stores energy. As it snaps back, some of that energy becomes the glider’s motion.", division: "B"),
            Event("Electric Vehicle", "How far does a wheel with a 20 cm circumference travel in 10 turns?", "Without slipping, it moves one circumference each turn. Ten turns cover 200 cm, or 2 m.", division: "C"),
            Event("Mission Possible", "How could a rolling ball lift a small flag?", "Let the ball land on one end of a lever. As that end falls, the other end lifts the flag.", division: "C"),
            Event("Roller Coaster", "Where is a rolling ball fastest on a smooth downhill track?", "At the bottom. As height decreases, gravitational potential energy changes into motion.", division: "B"),
            Event("Scrambler", "Why does a passenger keep moving when a cart stops suddenly?", "Inertia keeps the passenger moving until a force slows them down. A longer stopping time reduces the average force for the same change in momentum.", division: "B"),
            Event("Wright Stuff", "Why test a model plane several times with the same settings?", "Repeated flights show how much the flight time varies. That helps you judge whether a later adjustment really helped.", division: "C")
        ]),
        ("Inquiry & Nature of Science", "ruler", [
            Event("Codebusters", "How many different ways can you arrange four distinct letter tiles in a row?", "There are four choices for the first spot, then three, two and one. Multiply to get 24 arrangements."),
            Event("Engineering CAD", "What does a radius of 4 mm tell you about a circular hole?", "The edge is 4 mm from the center. The diameter across the hole is 8 mm.", division: "C"),
            Event("Experimental Design", "How could you test whether ramp height changes a car’s travel time?", "Change only the height. Keep the car, ramp length and release method the same. Time several runs at each height."),
            Event("Ping-Pong Parachute", "Why might a wider parachute fall more slowly?", "With the same load and shape, a larger canopy produces more air resistance at the same speed."),
            Event("Write It Do It", "How could you make “put the block next to the cup” more precise?", "Give a reference direction and distance. Try “Face the handle toward you. Place the block 2 cm to the right of the cup.”", division: "B")
        ])
    ]
}

/// One row in My topics: an event with the icon of its group.
private struct MyRow: Identifiable {
    let icon: String
    let event: Event
    var id: String { event.id }
}

struct Topics: View {
    let favorites: [String]
    let open: (Topic) -> Void
    @AppStorage private var division: String
    @AppStorage private var savedIDs: String
    @ObservedObject private var colors = TopicColors.shared
    @Environment(\.colorScheme) private var scheme
    @State private var choosingTopics = false
    @State private var search = ""

    init(learnerID: String, favorites: [String], open: @escaping (Topic) -> Void) {
        self.favorites = favorites
        self.open = open
        _division = AppStorage(wrappedValue: "B", LearnerRegistry.divisionKey(learnerID))
        _savedIDs = AppStorage(wrappedValue: "", LearnerRegistry.myTopicsKey(learnerID))
    }

    private var selectedIDs: Set<String> {
        Set(savedIDs.split(separator: ",").map(String.init))
    }

    private func selection(for topic: Topic) -> Binding<Bool> {
        Binding {
            selectedIDs.contains(topic.id)
        } set: { selected in
            var ids = selectedIDs
            if selected {
                ids.insert(topic.id)
            } else {
                ids.remove(topic.id)
            }
            savedIDs = ids.sorted().joined(separator: ",")
        }
    }

    /// The event's artwork in its topic color, so each topic is recognizable at a glance.
    private func badge(_ icon: String, _ topic: Topic, size: CGFloat = 44) -> some View {
        EventArtwork(symbol: icon, swatch: colors.swatch(for: topic), size: size)
    }

    /// Row background in the topic's color, so each event stands out in the list.
    private func rowTint(_ topic: Topic) -> Color {
        colors.swatch(for: topic).tint(scheme).opacity(scheme == .dark ? 0.22 : 0.12)
    }

    private var topicPicker: some View {
        NavigationStack {
            List {
                ForEach(Event.groups, id: \.title) { group in
                    Section(group.title) {
                        ForEach(group.events) { event in
                            Toggle(isOn: selection(for: event.topic)) {
                                HStack(spacing: 12) {
                                    badge(event.symbol, event.topic)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(event.name)
                                        Text(event.division.map { "Division \($0)" } ?? "Divisions B and C")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Choose topics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { choosingTopics = false }
                }
            }
        }
    }

    /// My topics with the learner's favorites first, in the order they were chosen.
    private var myTopics: some View {
        let ids = selectedIDs.union(favorites.map { Topic.event($0).id })
        let all = Event.groups.flatMap { group in group.events.map { MyRow(icon: $0.symbol, event: $0) } }
        let pinned = favorites.compactMap { name in all.first { $0.event.name == name } }
        let rest = all.filter { ids.contains($0.event.topic.id) && !favorites.contains($0.event.name) }
        return Section {
            ForEach(pinned + rest) { row in
                Button { open(row.event.topic) } label: {
                    HStack(spacing: 12) {
                        badge(row.icon, row.event.topic, size: 48)
                        Text(row.event.name).font(.headline)
                        if favorites.contains(row.event.name) {
                            Image(systemName: "star.fill").font(.caption).foregroundStyle(.secondary)
                                .accessibilityLabel("Favorite")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .listRowBackground(rowTint(row.event.topic))
            }
            Button { choosingTopics = true } label: {
                Label(ids.isEmpty ? "Choose topics" : "Edit topics", systemImage: "checklist")
            }
        } header: {
            Text("My topics")
        }
    }

    var body: some View {
        List {
            if search.isEmpty { myTopics }
            Picker("2027 division", selection: $division) {
                Text("B · Middle school").tag("B")
                Text("C · High school").tag("C")
            }.pickerStyle(.segmented)
            if search.isEmpty && selectedIDs.isEmpty {
                Button { open(.thermodynamics) } label: {
                    HStack(alignment: .top, spacing: 12) {
                        badge("thermometer.medium", .thermodynamics)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Thermodynamics").font(.headline)
                            Text("Full study program: lessons, flashcards, daily practice and weekly challenge")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }.padding(.vertical, 6)
                }
                .listRowBackground(rowTint(.thermodynamics))
            }
            ForEach(Event.groups, id: \.title) { group in
                let events = group.events.filter {
                    ($0.division == nil || $0.division == division) &&
                    (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search))
                }
                if !events.isEmpty {
                    Section {
                        ForEach(events) { event in
                            Button { open(event.topic) } label: {
                                HStack(spacing: 12) {
                                    badge(event.symbol, event.topic, size: 52)
                                    Text(event.name).font(.headline)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                            }
                            .listRowBackground(rowTint(event.topic))
                        }
                    } header: { Text(group.title) }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background {
            LinearGradient(colors: [Swatch.ember.tint(scheme).opacity(0.22), Color(uiColor: .systemGroupedBackground)],
                           startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        }
        .navigationTitle("SciOly topics")
        .sheet(isPresented: $choosingTopics) { topicPicker }
        .searchable(text: $search, prompt: "Find a 2027 event")
    }
}

/// Quick check for one event, shown as the first card of its study program.
/// It takes the topic color from the environment, like the other panels on the page.
struct QuickCheckCard: View {
    let event: Event
    let division: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Quick check", systemImage: "questionmark.circle").font(.headline)
            Text(event.question).font(.title3.bold())
            if let lesson = Event.lessons[event.name] {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Lesson").font(.headline)
                    Text(lesson).lineSpacing(5)
                }
            }
            DisclosureGroup("Check your answer") {
                Text(event.explanation).padding(.top, 10)
            }
            Link(destination: event.resources(in: division)) {
                Label("Official Division \(division) resources", systemImage: "arrow.up.right.square")
            }
        }
        .panel()
    }
}

/// An event's artwork: its symbol on a gradient in the topic's color.
struct EventArtwork: View {
    let symbol: String
    let swatch: Swatch
    var size: CGFloat = 44
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(LinearGradient(colors: [swatch.tint(scheme), swatch.deep],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            Image(systemName: symbol)
                .font(.system(size: size * 0.46, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Banner at the top of an event's study program: its artwork, name and division in the topic's color.
struct EventHero: View {
    let event: Event
    let swatch: Swatch
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 18) {
            Image(systemName: event.symbol)
                .font(.system(size: 42, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 84, height: 84)
                .background(.white.opacity(0.18), in: Circle())
            VStack(alignment: .leading, spacing: 6) {
                Text(event.name).font(.title2.bold()).foregroundStyle(.white)
                Text(event.division.map { "Division \($0)" } ?? "Divisions B and C")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
            }
            Spacer(minLength: 0)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [swatch.tint(scheme), swatch.deep],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
