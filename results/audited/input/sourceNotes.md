# Gizmo assembly line input analysis

## Sources and scope

Jerry Banks, John S. Carson II, Barry L. Nelson, and David M. Nicol present the case in *Discrete-Event System Simulation*, fifth edition, on printed pages 519 through 526, corresponding to PDF pages 524 through 531. Table 2 and printed page 520 give buffer capacities and flow rules. Tables 3 and 4 on page 521 give processing, replenishment, failure, and repair inputs. Table 5 on page 523 gives nominal cycle times, Table 6 on page 524 gives baseline utilization, and Table 7 on page 525 gives comparison results.

The *FP PEMSIM_KELOMPOK 3* presentation uses histograms on slides 10 and 11 for Case A, a single-machine queue. Slides 3, 6, and 8 give exponential interarrivals with a mean of 10 minutes, exponential processing with a mean of 7.5 minutes, and five 100,000-minute replications. Slide 12 covers warm-up for that queue. Those histograms serve as a presentation reference. The Gizmo parameters come from the book pages cited in the CSV files.

The book specifies assumed distributions and parameters. Neither PDF provides raw observations of the Gizmo line. The buffer before Station 1 stays full, so the assembly model has no random interarrival times. Loading and unloading take 10 and 5 seconds, respectively. Automated processing at Stations 4 and 5 takes 35 seconds. Station 6 has no random failures.

Printed pages 523 and 524 specify two hours of warm-up, five 24-hour observation days, and ten replications per configuration. The experiment totals 640 runs. The 64 configurations combine baseline or baseline plus one slot at each buffer before Stations 2 through 6, and one shared operator or two dedicated operators at Stations 4 and 5. Expected isolated availability for Stations 1 through 5 is 90 percent, calculated as mean time to failure divided by the sum of mean time to failure and mean time to repair.

The agreed implementation starts the simultaneous 30-minute break four hours after each shift begins and initializes empty buffers before Stations 2 through 6 and one full batch of each part. The shared operator handles requests in arrival order, with Station 4 winning simultaneous ties, and finishes each request before taking the next one. The failure clock runs during loading, processing, unloading, and replenishment at Stations 1 through 3. At Stations 4 and 5 it runs during loading, processing and unloading.

## Samples and charts

The synthetic samples illustrate the specified inputs. `syntheticInputSamples.csv` contains 1000 draws per stochastic station and input combination, for a total of 14000 draws. A local MATLAB random stream uses seed 13520. The Simulink experiment uses its own streams.

The bars show empirical density and the lines show theoretical density in the same units. `inputDiagnostics.csv` gives sample means, standard deviations, and ranges alongside theoretical means and standard deviations. EmpiricalCdfDistance is the maximum absolute difference between the empirical and theoretical cumulative distribution functions. It describes the draws from the implemented sampler. Validation against the production system requires field observations.

Uniform inputs have bounded ranges. Exponential times to failure have a right tail and are expressed in minutes as in the book. The model converts failure and repair times to seconds. An upper bound of `Inf` denotes an unbounded range.
