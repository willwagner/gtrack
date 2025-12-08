# Pre-Deployment Manual Testing Checklist (approx. 15 mins)

## 1. First-Time User Experience
- [ ] Delete and reinstall the app to simulate a fresh install.
- [ ] Complete the onboarding flow. Check that all steps are clear and settings are saved correctly.

## 2. Home Tab
- [ ] From the Home tab, start a "New Session".
- [ ] This should open the `NewGameView`.

## 3. Data Tab & Core Gameplay Loop
- [ ] Go to the Data tab.
- [ ] Tap the "+" to create a new game.
- [ ] Fill in game details (e.g., course name, date) and save.
- [ ] Open the newly created game from the list.
- [ ] Add a shot:
    - [ ] Select a club.
    - [ ] Enter shot details (e.g., distance, result).
    - [ ] Save the shot.
- [ ] Add at least 5 shots of different types (Driver, Approach, Putt).
- [ ] Edit a shot:
    - [ ] Tap on an existing shot.
    - [ ] Change some details (e.g., club or outcome) and save.
- [ ] Delete a shot:
    - [ ] Swipe to delete a shot from the list in the round details.
- [ ] End the game/round.
- [ ] Go back to the Data tab and delete the entire game.

## 4. Insights Tab
- [ ] After recording a few shots, go to the Insights tab.
- [ ] Verify that charts and stats are displayed.
- [ ] Check `ProgressReportView` to see if it reflects the recent shots.
- [ ] Check `PuttingPerformanceView` after adding some putts.
- [ ] If there are filters (like excluding practice shots), test them.

## 5. Settings Tab
- [ ] Go to the Settings tab.
- [ ] Check if there are any settings to change (e.g., `trendTrackingPeriod` from `ProgressReportView`). Change a setting and verify it persists after reopening the app.
- [ ] Look for an option to import/export data and check its basic function if available.
- [ ] Look for a "Reset data" or similar destructive action, and be careful with it.

## 6. General Checks
- [ ] Navigate between all tabs and views to check for crashes or major UI bugs.
- [ ] Rotate the device (if supported) on a few key screens to check layout.
- [ ] Switch between light and dark mode from the device settings to see if the app theme adapts correctly.
