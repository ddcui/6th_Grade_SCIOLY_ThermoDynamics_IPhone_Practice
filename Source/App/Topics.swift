import SwiftUI

private struct Event: Identifiable {
    let name: String
    let question: String
    let explanation: String
    let division: String?
    var id: String { name }

    init(_ name: String, _ question: String, _ explanation: String, division: String? = nil) {
        self.name = name
        self.question = question
        self.explanation = explanation
        self.division = division
    }

    func resources(in division: String) -> URL {
        let slug = name.lowercased().replacingOccurrences(of: " ", with: "-")
        let suffix = ["Scrambler", "Chemistry Lab"].contains(name) ? "-0" : ""
        return URL(string: "https://www.soinc.org/\(slug)-\(division.lowercased())\(suffix)")!
    }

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

struct Topics: View {
    let study: Study
    let openThermodynamics: () -> Void
    @State private var division = "B"
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List {
                Picker("2027 division", selection: $division) {
                    Text("B · Middle school").tag("B")
                    Text("C · High school").tag("C")
                }.pickerStyle(.segmented)
                if search.isEmpty {
                    Button(action: openThermodynamics) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Thermodynamics", systemImage: "thermometer.medium").font(.headline)
                            Text(study.currentLesson?.title ?? "Today’s lesson").foregroundStyle(.primary)
                            Text("\(study.finishedSteps) of \(study.dailySteps) tasks done today").font(.subheadline)
                        }.padding(.vertical, 6)
                    }
                }
                ForEach(Event.groups, id: \.title) { group in
                    let events = group.events.filter {
                        ($0.division == nil || $0.division == division) &&
                        (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search))
                    }
                    if !events.isEmpty {
                        Section {
                            ForEach(events) { event in
                                NavigationLink {
                                    ScrollView {
                                        VStack(alignment: .leading, spacing: 18) {
                                            Text(event.name).font(.largeTitle.bold())
                                            Text(event.question).font(.title2)
                                            DisclosureGroup("Check your answer") {
                                                Text(event.explanation).padding(.top, 10)
                                            }.panel()
                                            if event.name == "Thermodynamics" {
                                                Button("Open daily study", action: openThermodynamics).primaryAction()
                                            }
                                            Link(destination: event.resources(in: division)) {
                                                Label("Official Division \(division) resources", systemImage: "arrow.up.right.square")
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding()
                                    }
                                    .navigationTitle("Quick check")
                                    .navigationBarTitleDisplayMode(.inline)
                                } label: {
                                    Label(event.name, systemImage: group.icon)
                                }
                            }
                        } header: { Text(group.title) }
                    }
                }
            }
            .navigationTitle("SciOly topics")
            .searchable(text: $search, prompt: "Find a 2027 event")
        }
    }
}
