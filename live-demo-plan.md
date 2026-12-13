# Gizmo Desktop

- Extend the existing programmatic launcher and parameter editor. Keep scenario, duration and session options separate from the validated model configuration. Use grid layouts and single-owner callbacks (matlab-build-app, references/uifigure/grid-layout.md and callbacks.md).
- Put sequential execution and result storage in a handle class. Drive bounded steps from the existing world callback, never move Simulink or graphics handles to a background thread. Protect callbacks during export and release on close (references/background-tasks.md and timers.md).
- Use a dashboard with grouped navigation, a stable chart region, lazy construction and throttled line updates (references/archetypes/dashboard.md and matlab-build-chart references/animation.md). Compute metrics from settled events, record draws without advancing streams and compare only matched runs.
- Verify against the independent runner, historical data, MATLAB callbacks and native viewer. Save isolated demo evidence and an Indonesian walkthrough.
