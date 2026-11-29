# Lexia – Dyslexia Support Learning Application

# Introduction

Lexia is an Android mobile learning application designed to support children with dyslexia in improving their reading and spelling skills through interactive and child-friendly learning activities.

The application has two separate interfaces: a parent interface and a child interface. Parents can create and manage child profiles, scan printed reading materials and share them with their children, analyze word difficulty, and follow each child's progress from a dashboard. Children sign in with a Family Code and a picture PIN, then practice through educational games, read short stories aloud with speech recognition feedback, and read the books their parents share with them.

Lexia assists children by:

* Providing educational games such as Letter Scramble, Word Matching, and Listen & Spell, arranged across six levels.

* Offering a Short Story section where children read aloud and receive a score and word-by-word feedback, using a speech recognition model fine-tuned on children's speech.

* Using a rule-based word difficulty scoring system to classify words as Easy, Medium, or Hard.

* Highlighting difficult words in scanned books and reading them aloud with text-to-speech.

* Offering an optional OpenDyslexic font for easier reading.

* Allowing parents to track game and reading progress through a dedicated parent dashboard.

Unlike traditional learning applications, Lexia combines dyslexia-friendly design, interactive learning activities, OCR text capture, speech-based reading assessment, and a custom word difficulty scoring system to create a supportive reading and spelling environment.

# Technologies Used

Lexia uses a combination of mobile, cloud, backend, and AI tools:

**Mobile Application**

* Flutter — Used to develop the Android mobile application.

* Dart — Used as the main programming language for the Flutter application.

* Google ML Kit — Used for on-device text recognition (OCR) when scanning books, and for detecting English text.

* Flutter TTS — Used for text-to-speech in the Listen & Spell game and for reading scanned books aloud.

* Android Emulator — Used to run and test the application on a virtual Android device.

**Firebase Services**

* Firebase Authentication — Used for parent email and password login, and for separate child sign-in through the Family Code and picture PIN.

* Cloud Firestore — Used to store parent accounts, child profiles, vocabulary data, stories, scanned books, and learning progress.

* Firebase Storage — Used to store scanned book images.

* Cloud Functions (Node.js) — Used for secure server-side operations such as child login, Family Code and picture PIN management, and account and profile deletion.

**Backend Services**

* Python — Used to process the vocabulary corpus, apply the word difficulty scoring rules, and build the backend services.

* Flask — Used to build the Word Analyzer service and the speech recognition (ASR) service.

* Google Cloud Run — Used to host both backend services.

* Node.js — Used for Firebase Admin SDK scripts and generative AI processing workflows.

* Google Colab — Used for dataset preparation, corpus processing, and fine-tuning the speech recognition model.

**Speech Recognition**

* Lexia's own speech recognition model — Built by fine-tuning OpenAI's pretrained Whisper Small model on public datasets of children's English speech, so it better understands how children read aloud. This custom model transcribes the child's reading in the Short Story section.

* Hugging Face Transformers and Hugging Face Hub — Used to fine-tune Lexia's model, store it, and load it in the speech recognition service.

* PyTorch and librosa — Used to run the model and prepare the audio.

**Generative AI**

* Google Generative AI / Gemini API — Used for text validation and image validation during the educational content preparation process.

* Claude (Anthropic) — Used to write the short stories and the prompts for their illustrations.

* Nano Banana (Google Gemini 2.5 Flash Image) — Used to generate the story illustrations.

**Development and Version Control Tools**

* Visual Studio Code — Used as the main development environment.

* GitHub — Used for version control, collaboration, and storing the project repository.

# Launching Instructions

## 1. Clone the Repository

```bash
git clone https://github.com/Zuhd4/2026-GP1-6.git
cd 2026-GP1-6
```

## 2. Mobile Application Setup

Install the Flutter dependencies:

```bash
flutter pub get
```

Run the application on an Android emulator or connected Android device:

```bash
flutter run
```

Make sure Flutter SDK, Android Studio, and Android Emulator are installed and configured before running the application.

**Note**: The Word Analyzer and speech recognition services are deployed on Google Cloud Run, and the Cloud Functions are deployed on Firebase, so no local backend setup is required to run the mobile application. An internet connection is required for login, progress saving, word analysis, and reading assessment.
