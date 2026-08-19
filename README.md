# EEG Analysis v3

A MATLAB batch-processing and analysis framework for multi-channel EEG and LFP recordings.  
Supports ABF, EDF/BDF, Neuralynx NCS, Blackrock NSx, and Intan RHD file formats with a GUI-driven project manager and a fully asynchronous batch processing engine.

---

## Quick Start

1. Open MATLAB and navigate to the project root folder.
2. Run `startup` — this adds all sub-modules to the MATLAB path and opens the **Project Manager** GUI automatically.
3. In the GUI, click **New Project** to register a recording folder.
4. Click **Edit Protocol** to attach or create an analysis protocol.
5. Click **Process** to start asynchronous batch processing.
6. Click **Show Detail** to inspect per-project progress and results.

---

## Directory Structure

```
EEG_analysis_v3/
├── startup.m               ← Entry point: run this to launch the app
├── core/                   ← Domain classes
│   ├── Recording_data.m    ← Raw multi-channel signal container
│   ├── Recording_file.m    ← Wraps Recording_data + metadata
│   ├── Recording_info.m    ← Metadata value object (fs, electrode, date)
│   ├── Analysis.m          ← Protocol execution and result display
│   ├── opto_description.m  ← Optogenetics stimulation metadata
│   └── Pharmacology_description.m
├── pipeline/               ← Batch processing engine
│   ├── project_processor.m     ← Manages one project folder
│   ├── main_job_distributer.m  ← Async batch job dispatcher
│   ├── run_protocol_one_file.m ← Worker called by batch()
│   └── project_reader.m        ← Reads saved project state
├── gui/                    ← App Designer GUIs
│   ├── Project_manager.mlapp       ← Main project overview GUI
│   ├── Protocol_editor.mlapp       ← Create/edit analysis protocols
│   ├── individual_data_viewer.mlapp
│   ├── Continuous_data_viewer.mlapp
│   └── plotting_stats_selection.mlapp
├── signal_processing/      ← Signal utilities
│   ├── SignalProcessing.m          ← Static utility class
│   ├── bring_to_baseline.m
│   ├── lowpass_gauss.m
│   ├── detect_peak_first_deflection.m
│   └── Custom_functions/   ← User-defined analysis protocols
├── loaders/                ← Format-specific file readers
│   ├── FileLoaderFactory.m
│   ├── loading_abf.m
│   ├── loading_EDF.m
│   ├── loading_NLX_NCS.m
│   ├── loading_NSx.m
│   └── loading_rhd.m
├── plotting/               ← Plotting helpers (static PlottingUtils class)
├── stats/                  ← Statistical test helpers (static StatsUtils class)
├── utils/                  ← File-system utilities (static FileUtils class)
└── third_party/            ← Vendor libraries (abfload, Neuralynx, Intan, Blackrock)
```

---

## Supported File Formats

| Format          | Loader class       | Extensions        |
|-----------------|--------------------|-------------------|
| Axon ABF        | `loading_abf`      | `.abf`            |
| EDF / BDF       | `loading_EDF`      | `.edf`, `.bdf`    |
| Neuralynx NCS   | `loading_NLX_NCS`  | `.ncs`            |
| Blackrock NSx   | `loading_NSx`      | `.ns4`, `.ns5`    |
| Intan RHD       | `loading_rhd`      | `.rhd`            |

The correct loader is selected automatically based on the file extension via `FileLoaderFactory`.

---

## Adding Custom Analysis Functions

1. Create a `.m` file in `signal_processing/Custom_functions/` with this signature:

   ```matlab
   function [results, plot_fn, rec_data, unused, avg_dim, plot_type] = ...
       my_analysis(rec_data, is_test, varargin)
   ```

2. Open the **Protocol Editor** GUI (`Edit Protocol` button) to register the function in a protocol `.mat` file.
3. Re-run `startup` (or call `rec.read_external_functions()`) so the new function is discovered.
4. The function is now selectable in the Project Manager.

---

## Key Concepts

| Concept | Description |
|---------|-------------|
| **Project** | A root folder containing group sub-folders with recording files. Managed by `project_processor`. |
| **Protocol** | A `.mat` file describing a sequence of analysis steps. Created with Protocol Editor. |
| **Batch job** | Each file is processed asynchronously by `batch()` → `run_protocol_one_file`. Results are saved as `<filename>_Analysis.mat`. |

---

## Stopping / Resuming Processing

- Click **Stop** in the Project Manager to gracefully halt batch jobs and save progress.
- Click **Process** again on a partially-processed project to resume from where it left off.
- State is persisted in `masterfile.mat` at the project root.

---

## Disclaimer

This software is provided "as is", without warranty of any kind, express or implied,
including but not limited to the warranties of merchantability, fitness for a
particular purpose, and noninfringement. It is intended for research use only and has
not been validated for clinical or diagnostic purposes.

In no event shall the author(s) be liable for any claim, damages, or other liability,
whether in an action of contract, tort, or otherwise, arising from, out of, or in
connection with the software or the use or other dealings in the software — including,
without limitation, any misuse of the software or of data processed with it.

Users are solely responsible for verifying the correctness of any results produced by
this software and for ensuring their use of it complies with applicable laws,
regulations, and institutional policies (e.g., IRB/ethics approval, data privacy
requirements).
