# Widget quota colors

The desktop widget uses the same weekly allowance ring and palette as the menu bar. Green applies above 25%, orange from 10% through 25%, and red below 10%. The widget includes a percent sign and keeps the reset time, stale state, and seven-day token count visible in both sizes.

The existing model tests cover the color boundaries through the shared alert state. Build both targets and preview the widget at 96%, 18%, and 7% to check ring and number contrast and layout. An unavailable allowance retains its existing text state. This change adds no inputs, secrets, or network calls.
