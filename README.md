# MoneyMynd

MoneyMynd is a sleek, modern financial management and expense-sharing application built with Flutter and Firebase. It provides powerful tools for both personal expense tracking and group debt management, wrapped in a premium, highly-polished user interface.

## 🚀 Features

### Group Expense Sharing
- **Initiate Splits:** Easily add shared expenses, choose categories, and split costs among group members.
- **Activity Timeline:** A chronological, beautifully rendered feed of all group transactions and settlements.
- **Debt Optimization:** Choose between raw, direct debts or an optimized "simplified" debt calculation that minimizes the total number of transactions needed to settle up.
- **Settle-Up Workflow:** Clear, actionable tiles to view who owes whom. Request payments, approve incoming settlements, and clear balances seamlessly.
- **Action Center:** A centralized hub to review pending transactions and sync data.

### Personal Finance (Notebooks)
- **Transaction Tracking:** Log daily personal expenses and income.
- **Visual Analytics:** View detailed charts and visual breakdowns of your spending habits.
- **Sleek Dashboards:** Floating summary modals, quick-swipe actions on transaction tiles, and comprehensive category tracking.

### UI & UX (The "MoneyMynd Aesthetic")
- **Modern Design Language:** Heavy reliance on clean, minimalist UI patterns using `Montserrat` typography.
- **Subtle Elegance:** Use of neutral palettes (`Colors.grey.shade50`), ultra-thin borders, and selective pops of color to highlight actionable items.
- **Micro-Interactions:** Swipable tiles, sleek custom tab bars, and smooth modal sheets.

---

## ⚖️ Architecture & Trade-offs

Building a real-time financial application requires balancing responsiveness, data consistency, and architectural complexity. Here are some of the key trade-offs made during development:

### 1. NoSQL Firestore vs. Relational Database
- **Trade-off:** We chose Firebase Firestore for its unparalleled real-time synchronization and offline support. 
- **Impact:** While it allows groups and notebooks to update instantly across devices, it lacks native relational joins. This requires us to denormalize data (e.g., storing usernames alongside UIDs in transaction documents) to avoid N+1 query problems when rendering lists, at the cost of slightly higher storage and update complexity if a user changes their profile.

### 2. Optimistic UI Updates vs. Absolute Consistency
- **Trade-off:** To maintain a "snappy" premium feel, many interactions (like swiping a tile or toggling a state) use Optimistic UI updates—changing the local state immediately while the network request processes in the background.
- **Impact:** This drastically improves perceived performance. The trade-off is the edge case where a network failure occurs, requiring us to carefully handle error rollbacks to prevent the UI from desyncing with the backend truth.

### 3. Client-Side Debt Simplification
- **Trade-off:** The algorithm to calculate "Simplified Debts" (minimizing transactions within a group) is computationally complex.
- **Impact:** Processing this on the client allows for immediate toggling between "Direct" and "Simplified" views without waiting for a server round-trip. However, for extremely large groups with thousands of transactions, this could impact client-side performance, requiring careful memoization and state management.

### 4. Custom UI Components vs. Material Defaults
- **Trade-off:** Standard Flutter Material widgets (like `TabBar` and `AppBar`) are fast to implement but often feel generic.
- **Impact:** We invested significant time building bespoke components—like the 2-liner Action Center titles and the custom, equally-divided minimalist tab rows—to achieve a specific aesthetic. This increases the codebase size and maintenance overhead but successfully delivers a highly differentiated, premium user experience.

## 🛠 Getting Started

1. Clone the repository.
2. Ensure you have Flutter installed.
3. Run `flutter pub get` to install dependencies.
4. Run the app using `flutter run` on your preferred emulator or physical device.

*(Note: Requires a valid `firebase.json` and `google-services.json`/`GoogleService-Info.plist` configured with your Firebase project).*
