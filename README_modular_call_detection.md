# Modular Call Detection and Annotation GUI

## Overview

This software provides a semi-automated workflow for detecting, visualizing, reviewing, and annotating acoustic calls in multi-channel microphone recordings. It is designed for analysis of brief transient acoustic events, such as animal vocalizations or biosonar calls, in recordings where a human analyst benefits from both automated candidate detection and manual quality control.

The software supports waveform files (`.wav`) and MATLAB data files (`.mat`). Regardless of source format, recordings are converted into a common internal representation consisting of a sampled signal matrix, sampling frequency, time vector, and per-call annotation structures. This unified data model allows the same detection and review pipeline to be applied across recording formats.

At a high level, the software performs four tasks:

1. **Import and standardize acoustic recordings**
2. **Detect candidate calls on a selected channel**
3. **Estimate temporal call boundaries**
4. **Support manual review, correction, and export of annotated detections**

---

## Intended analytical use

The software is intended for datasets in which calls are brief, sparse, and embedded in longer acoustic recordings, especially when:

- a primary detection channel can be selected from a multi-channel array,
- the signal-to-noise ratio varies across channels,
- fully automated detection is undesirable without human verification,
- call onset and offset timing are needed for downstream analyses, and
- a reproducible record of call annotations must be saved for later analysis.

Typical downstream uses include:

- call counting,
- temporal call-rate analysis,
- alignment of calls with behavior or tracking,
- manual generation of ground-truth labels,
- selection of calls for beam-pattern or spectral analysis,
- quality-control steps prior to larger statistical pipelines.

---

## Input representation

The core input is a sampled acoustic signal

\[
\mathbf{X} \in \mathbb{R}^{N \times C}
\]

where:

- \(N\) is the number of time samples,
- \(C\) is the number of channels,
- \(X[n,c]\) is the signal amplitude at sample \(n\) on channel \(c\).

The sampling frequency is

\[
f_s \; [\mathrm{Hz}]
\]

and the corresponding time vector is

\[
t[n] = \frac{n}{f_s}, \qquad n = 0,1,\dots,N-1.
\]

For waveform files, the imported signal is read directly from the audio container and converted into this representation. For MATLAB files, the software expects a compatible signal matrix and sampling frequency, then applies the same downstream operations.

---

## Channel overview and selection

For multi-channel recordings, the software generates a compressed overview of each channel to support rapid visual selection of the most informative detection channel. This is done by dividing the signal into non-overlapping blocks of length \(L\) samples and computing the maximum absolute amplitude in each block:

\[
R[k,c] = \max_{n \in \mathcal{B}_k} |X[n,c]|,
\]

where \(\mathcal{B}_k\) is the \(k\)-th block of length \(L\).

This produces a reduced representation

\[
\mathbf{R} \in \mathbb{R}^{K \times C}, \qquad K = \left\lfloor \frac{N}{L} \right\rfloor,
\]

which is used only for visualization. The purpose of this step is not detection itself, but rapid inspection of channel quality and relative event prominence across channels.

Using the maximum absolute value rather than the raw maximum ensures that both positive and negative excursions contribute equally to the overview, which is important for zero-centered acoustic waveforms.

---

## Candidate call detection

### Detection strategy

Candidate detection is performed on a user-selected channel. The selected single-channel waveform is

\[
x[n] = X[n,c^*],
\]

where \(c^*\) denotes the chosen channel.

The detector first computes a smoothed amplitude envelope using a moving average of the absolute signal:

\[
e[n] = \frac{1}{M} \sum_{m=0}^{M-1} |x[n-m]|,
\]

where \(M\) is the envelope smoothing window in samples.

This envelope reduces fast carrier oscillations while preserving transient call energy. Candidate calls are then identified as local peaks in \(e[n]\) that satisfy two constraints:

1. **Minimum peak height**
2. **Minimum peak distance**

Formally, a sample index \(n_i\) is accepted as a candidate call location if it is a local maximum of \(e[n]\) and satisfies

\[
e[n_i] \geq \theta
\]

and

\[
|n_i - n_j| \geq d_{\min} \quad \text{for all distinct accepted peaks } i,j,
\]

where:

- \(\theta\) is the amplitude threshold,
- \(d_{\min}\) is the minimum allowed pulse interval in samples.

The pulse interval threshold is set from a user-defined minimum pulse interval in milliseconds:

\[
d_{\min} = \left\lfloor \frac{\Delta t_{\min}}{1000} f_s \right\rfloor.
\]

### Analytical rationale

This strategy is appropriate when calls appear as brief, high-energy transients separated by silent or lower-energy intervals. The envelope-based approach is computationally simple, robust to waveform polarity, and suitable for interactive review workflows.

Its main purpose is to provide a conservative set of candidate events that can be verified by a human observer rather than to function as a fully autonomous classifier.

---

## Estimation of call onset and offset

After a candidate peak is identified, the software estimates call start and end boundaries in a local window centered on the detected peak.

### Local window extraction

For each detected peak at sample \(n_i\), a local segment is extracted:

\[
x_i[m] = x[n_i + m], \qquad m \in [-W, W],
\]

where \(W\) defines the half-window length in samples.

### Energy representation

Within this local segment, instantaneous energy is estimated as

\[
p_i[m] = x_i[m]^2.
\]

This energy is smoothed and converted to decibel scale:

\[
P_i[m] = 10 \log_{10}(\widetilde{p_i[m]} + \varepsilon),
\]

where \(\widetilde{p_i[m]}\) denotes the smoothed energy and \(\varepsilon\) is a small positive constant added to avoid the logarithm of zero.

### Noise-floor estimation

A baseline noise level is estimated from an early portion of the local window:

\[
N_i = \frac{1}{Q} \sum_{m=1}^{Q} P_i[m],
\]

where \(Q\) is the number of samples used to estimate the local baseline.

### Boundary rules

Let \(m_{\mathrm{peak}}\) denote the location of the maximum value of \(P_i[m]\). The onset and offset are estimated by finding threshold crossings relative to the local baseline.

When local signal-to-noise ratio is adequate, the software uses different criteria for onset and offset:

- onset at approximately **3 dB above baseline**,
- offset at approximately **1 dB above baseline**.

That is,

\[
P_i[m_{\mathrm{start}}] \approx N_i + 3 \, \mathrm{dB},
\]

\[
P_i[m_{\mathrm{end}}] \approx N_i + 1 \, \mathrm{dB}.
\]

If the peak energy is not substantially above baseline, a more conservative criterion using the baseline itself is applied instead.

These asymmetric thresholds reflect a practical analytical compromise: onset estimation is made stricter to avoid premature inclusion of noise, whereas offset estimation is slightly more permissive to avoid truncating the call tail.

### Tail refinement

After the initial onset-offset estimate, the tail of the call is refined by evaluating the decay of the smoothed local energy envelope. The end boundary is truncated when the post-peak energy decays below a small fraction of the local maximum energy:

\[
e_{\mathrm{tail}}[m] < \alpha \cdot \max(e_{\mathrm{tail}}),
\]

with

\[
\alpha = 10^{-3}.
\]

This step helps exclude long low-energy tails and better isolate the principal acoustic event.

---

## Spectrotemporal visualization

The detailed review interface displays both waveform and spectrogram views for the active channel.

The short-time Fourier transform is computed as

\[
S(\tau,f) = \sum_{n=-\infty}^{\infty} x[n] \, w[n-\tau] \, e^{-j 2\pi f n / f_s},
\]

where \(w[\cdot]\) is a finite analysis window. The displayed spectrogram corresponds to log power:

\[
\mathrm{Spec}(\tau,f) = 10 \log_{10} |S(\tau,f)|^2.
\]

This representation allows the analyst to assess temporal placement, spectral structure, call overlap, and noise contamination.

The waveform view and spectrogram view are linked along the time axis, so call timing can be evaluated simultaneously in amplitude and frequency domains.

---

## Manual annotation and quality control

The software is intentionally designed as a **semi-automated** annotation workflow.

After automated candidate detection, the user may:

- add missed calls,
- remove false positives,
- inspect calls on alternate channels,
- reload previous annotations,
- save corrected detections.

### Manual addition of calls

When the user adds a call near a chosen time point, the software searches within a local tolerance window and snaps the annotation to the nearest local maximum in the selected channel. This improves temporal consistency relative to hand-clicking alone.

### Manual removal of calls

Calls can be removed in a time-bounded region selected by the user, which is useful when the automatic detector has marked noise bursts, artifacts, or multi-peak structures that should not be treated as independent calls.

The purpose of this human-in-the-loop design is to balance efficiency and accuracy: automation reduces repetitive effort, while human inspection preserves analytical reliability in challenging acoustic data.

---

## Track-aligned analysis support

If behavioral or positional tracking data are available, the software can load a track file and estimate the time interval over which the tracked subject is validly represented. This interval is displayed on waveform, spectrogram, and overview panels.

This does not itself perform kinematic analysis, but it provides temporal context for analyses that later relate acoustic calls to tracked movement, behavioral epochs, or task segments.

---

## Output data structure

The final output is a MATLAB detection file containing the reviewed call annotations and auxiliary information needed for downstream analysis.

Each detected call is represented by a structured record containing at least:

- the peak sample index,
- the channel on which the call was marked,
- estimated call start and end sample indices,
- placeholders for additional properties such as bandwidth or quality flags.

This structure supports later extraction of:

- call times,
- inter-call intervals,
- call durations,
- call-aligned spectral measurements,
- event synchronization with external data streams.

---

## Analytical assumptions and limitations

The method makes several assumptions:

1. Calls appear as transient peaks in one channel that is suitable for detection.
2. A moving-envelope detector is sufficient to recover candidate events.
3. A local energy-based threshold crossing is adequate for estimating onset and offset.
4. Human review remains the final arbiter of event validity.

As a consequence, the software is not intended to replace advanced automated classifiers or multi-channel source-localization algorithms. It is best viewed as an annotation and preprocessing tool for structured acoustic analysis.

Potential limitations include:

- sensitivity to threshold choice,
- dependence on the selected channel,
- possible under-segmentation of overlapping calls,
- possible over-segmentation of complex multi-peak events,
- reduced comparability of threshold values across file formats if amplitude scaling differs.

For waveform input specifically, amplitudes are typically normalized by the audio file format rather than preserved as calibrated voltage units. Therefore, absolute detection thresholds may not be directly comparable to thresholds used on raw acquisition files.

---

## Summary

In summary, this software implements a semi-automated call-detection workflow for acoustic recordings by:

1. standardizing imported recordings into a common signal representation,
2. summarizing multi-channel data for rapid channel selection,
3. detecting candidate calls from a smoothed amplitude envelope,
4. estimating call boundaries from local energy structure,
5. displaying waveform and spectrogram views for review,
6. enabling manual correction and validation,
7. exporting annotated detections for later quantitative analysis.

This makes the software well suited for research workflows that require reproducible, reviewable event annotation prior to downstream temporal, spectral, or behavior-linked analyses.
