# Science Olympiad iPhone app — project context

Exported December 17, 2026

## Confirmed direction

Build an iPhone app for a sixth grader preparing for Science Olympiad. Start with thermodynamics. Include flashcards and daily problems. The current task is to define scope, features and usage before implementation.

## Current state

Working directory is ~/jamescui/gptdev/HeatLab. HeatLab is a placeholder name. Source/ and HeatLab.xcodeproj/ are empty directories. No code or usable Xcode project exists yet. Swift 6.3.3 is available. The active developer directory points to Command Line Tools and xcodebuild requires full Xcode.

## Competition context

The [2027 Division B standards chart](https://www.soinc.org/sites/default/files/uploaded_files/2027_Division_B_Standards_Chart.pdf) describes a written test and a heat-collection device challenge. Confirm the target season and review its event rules before finalizing coverage.

## Proposed design awaiting approval

- First release could include short illustrated lessons, multiple-choice and calculation practice, worked explanations, a mistake notebook, progress by concept and timed mock tests.
- Possible later additions include simulations, AI tutoring, parent controls, badges, streaks and additional science topics.
### Flashcards

- Group cards by concept. Each front asks one question. The back gives a short answer and an example or diagram. For example, “Why does a metal spoon feel colder than a wooden spoon at the same room temperature?” Metal conducts heat away from a warm hand faster.
- Show due cards first, then new cards from completed lessons. Students can also browse any deck.
- After revealing the answer, choose Again, Hard or Got it. Again returns the card later in the session and tomorrow. Hard schedules it tomorrow. Consecutive Got it ratings advance review intervals through 1, 3, 7, 14 and 30 days. Again or Hard resets that sequence.

### Daily problems

- Each local calendar day, offer three problems covering a recent lesson, a weak concept and an older topic. Start beginners with temperature and thermal energy. Mix conceptual questions with calculations as students learn the required formulas.
- Save the day's set and answers so students can pause and resume. Show first-attempt accuracy separately from retries. After each answer, explain the reasoning and show calculation steps with units when applicable.
- Add misses to the mistake notebook and queue a related flashcard for tomorrow. Reuse an existing card when available. Offer a similar problem in a later set to check understanding.
- Show completion, cards due and accuracy by concept on the dashboard. Missed days do not create a backlog of problem sets.

### Sample 20-minute session

Spend 3 minutes reviewing due flashcards, 5 learning a concept, 7 solving daily problems, 3 revisiting mistakes and 2 checking progress.

### Candidate curriculum

1. Temperature and thermal energy
2. Celsius, Fahrenheit and Kelvin
3. Conduction, convection and radiation
4. Thermal equilibrium
5. Specific heat capacity and calorimetry
6. States of matter and phase changes
7. Laws of thermodynamics
8. Insulation and heat collection
9. Experimental design and data analysis
10. Competition preparation

## Resume here

Invite the user to describe their intended scope, features and usage. Clarify the intended audience (individual, team or public), preferred learning format, difficulty progression, source materials, AI tutoring, parent involvement and languages (English only or English and Chinese). Decide how much to cover the device challenge. Record decisions in a product requirements document before coding.
