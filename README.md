# Radio Quiz - Amateur Radio License Practice App (Taiwan)

Practice for Taiwan’s **Amateur Radio License Exam** with question banks for **Levels 1, 2, and 3**. Choose a timed exam simulation, a short daily practice session, or a review of previously missed questions.

---

## **App Interface and Functionality**

### **Home and Practice Modes**

Choose a level to see its exam question count, passing score, and time limit, then select a practice mode.

| Mode | How it works |
| --- | --- |
| General Exam (一般考試) | Take a timed practice exam with randomly selected questions. Submitted exams save missed questions for that level. |
| Daily Practice (每日一練) | Answer 10 questions without a timer. The app can include up to five previously missed questions and fills the remaining slots from the question bank. |
| Wrong Answer Review (錯題複習) | Revisit saved mistakes without a timer. You can clear the selected level’s records from its settings menu. |

<div align="center">
  <img src="docs/screenshots/home.jpg" alt="Home screen with Levels 1, 2, and 3" width="30%" />
  <img src="docs/screenshots/practice-modes.jpg" alt="Level 1 exam details and the three practice modes" width="30%" />
</div>

### **Quiz Page**

- View the current question number, four answer choices, and any accompanying diagram. Timed exams also display a countdown.
- Swipe left or right to move between questions, or tap a question number to jump directly to it. The navigation bar shows which questions you’ve answered.
- The submission prompt shows how many questions are unanswered.

<div align="center">
  <img src="docs/screenshots/quiz.jpg" alt="Timed quiz with a text question and question navigation" width="30%" />
  <img src="docs/screenshots/quiz-with-diagram.jpg" alt="Timed quiz with a circuit diagram and a selected answer" width="30%" />
</div>

### **Results Page**

See how many questions you answered correctly and, for a general exam, the passing score. Use the color-coded question numbers to review any question and see the correct answer alongside your selection.

<div align="center">
  <img src="docs/screenshots/results.jpg" alt="Quiz results with the score, passing threshold, and highlighted correct answer" width="30%" />
</div>

---

## **Tech Stack**
- **Flutter** (Cross-platform development)
- **Dart** (Programming language used for Flutter development)
- **SQLite** (Question banks and wrong-answer records)

---

## **How to Run**

1. **Install Flutter** (Follow the [official guide](https://docs.flutter.dev/get-started/install)).
2. Clone the repository and navigate to the project folder:
   ```sh
   git clone https://github.com/jim881115/RadioQuiz.git
   cd RadioQuiz
   flutter pub get
   flutter run
   ```

## **Future Updates**
- Add historical test result tracking
