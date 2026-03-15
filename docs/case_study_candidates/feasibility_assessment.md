# Feasibility Assessment: GBR and trophiCH Datasets

**Date:** 2026-03-15
**Purpose:** Brutally honest assessment of whether preprocessed datasets exist for immediate analytics and figure generation on a Mac laptop, without HPC resources.

---

## 1. Great Barrier Reef (Hock et al. 2017, PLOS Biology)

**Paper:** https://journals.plos.org/plosbiology/article?id=10.1371/journal.pbio.2003355

### What is available

| Item | Details |
|------|---------|
| **Connectivity data** | `HocketalPLOSnets.zip` (110.9 MB) on Zenodo (doi:10.5281/zenodo.1017925) |
| **Format** | Source-sink connectivity matrices in "source-sink format" (likely edge-list CSVs or adjacency matrices) |
| **License** | CC-BY 4.0, fully open, no authentication required |
| **Networks** | 208 directed connectivity networks varying by pelagic larval duration and spawning season |
| **Nodes** | ~3,806 reef polygons |
| **R code** | `Hocketal_Rcode.txt` (674 bytes) for GLM reproduction |
| **Reef coordinates** | Available from GBRMPA spatial data (http://www.gbrmpa.gov.au/resources-and-publications/spatial-data-information-services) |

### Feasibility for Mac laptop

| Concern | Assessment |
|---------|-----------|
| **Download size** | 110.9 MB. Trivial. |
| **Memory for adjacency matrix** | A 3,806 x 3,806 dense Float64 matrix = ~116 MB. Comfortable on any Mac with 8+ GB RAM. A sparse representation would use far less. |
| **208 networks** | If all loaded simultaneously: 208 x 116 MB = ~24 GB. WOULD EXCEED most laptop RAM. But you would process one network at a time, not all at once. Processing one or a few networks at a time is fine. |
| **Computation** | K-core, betweenness, eigenvalue decomposition on 3,806-node graphs are all feasible. Julia's `Graphs.jl` handles graphs with 10k+ nodes routinely. Eigenvalue computation (LAPACK) on a 3,806 x 3,806 matrix takes seconds. |
| **Verdict** | **FEASIBLE on laptop** |

### What is NOT available (critical gap)

**There is NO preprocessed food web (trophic network) for GBR in this dataset.**

The Hock et al. data provides only larval *connectivity* between reefs. It tells you which reefs are connected by dispersal. It does NOT contain:
- Species interaction data (who eats whom)
- Food web adjacency matrices
- Trophic structure of any kind

To run the full EcoRiskNetworks.jl pipeline (Scale I + Scale II + Scale III), you would need a GBR food web FROM A SEPARATE SOURCE.

**Available GBR food web sources:**
- Gribble (2003): Ecopath model with ~32 functional groups. Published by Queensland DPI. Available via EcoBase (ecobase.ecopath.org). This is a single aggregated model for the whole GBR, not site-specific.
- Converting an Ecopath model to an adjacency matrix requires extracting the diet composition matrix and thresholding it. The diet matrix (32 x 32) is small enough to process trivially.

**The problem:** You have ONE food web (32 groups) for the ENTIRE GBR, applied identically to all 3,806 reefs. This means Scale I (local trophic analysis) would be identical across all sites. There would be no site-to-site variation in local fragility. The only variation would come from Scale II (connectivity position).

This is actually WORSE than the Caribbean case study, where at least you have 3 slightly different 265-guild food webs. With GBR, you would have 3,806 copies of the exact same 32-group web.

### Bottom line for GBR

| Aspect | Verdict |
|--------|---------|
| Scale II (connectivity) | **EXCELLENT.** 3,806 reefs, 208 networks, real dispersal data, open access, laptop-feasible |
| Scale I (local trophic) | **POOR.** Single 32-group Ecopath model for entire GBR. No site-level food web variation. Would need to be applied uniformly to all reefs. |
| Scale III (cross-scale) | **WEAK.** Without local food web variation, fragility index is identical across all sites. Cross-scale synthesis collapses to connectivity ranking only. |
| Overall | **The GBR connectivity data is superb but insufficient alone.** It demonstrates Scale II beautifully but cannot demonstrate the multi-scale integration that is the framework's differentiator unless paired with site-specific food web data that does not currently exist in preprocessed form. |

---

## 2. trophiCH Swiss Metaweb (Reji Chacko et al. 2025, Scientific Data)

**Paper:** https://www.nature.com/articles/s41597-025-05487-7
**Data:** https://www.envidat.ch/dataset/trophich-a-swiss-foodweb

### What is available

| Item | Details |
|------|---------|
| **Metaweb** | `trophich.zip` on EnviDat. CC-BY 4.0, open access. |
| **Species** | 23,151 species (vertebrates, invertebrates, vascular plants) |
| **Interactions** | 1,112,073 trophic interactions |
| **Key files** | `00_empirical_metaweb.csv` (raw), `01_final_metaweb.csv` (processed with inferences) |
| **Additional files** | Taxa checklist, data source metadata, generalist species lists, R scripts |
| **Format** | CSV edge lists (consumer-resource pairs) |

### Site-specific community data (from companion papers)

**Blackman et al. 2022 (Communications Biology)** -- GitHub: `RosettaBlackman/RiverDNA`

| File | Contents |
|------|----------|
| `River_DNA.csv` | **Site x genus presence/absence matrix** (73 sites x genera) |
| `DMat.csv` | **Consumer-resource matrix** (diet matrix for detected taxa) |
| `Link.csv` | **Food web edge list** (consumer-resource pairs) |
| `Func.csv` | Functional feeding group classifications |
| Raw eDNA counts | Three CSV files with ZOTU counts (16S, COI, 12S markers) |

**Machler et al. 2020 (Nature Communications)** -- GitHub: `lucarraro/eDITH-thur`

| File | Contents |
|------|----------|
| `GenusData.m` | **50 EPT genera x 61 sites** occurrence data (eDNA + kicknet) |
| `SitesFunWorks_coordinates.xlsx` | **Site coordinates** (lat/lon for all 61 sites) |
| `ThurData.m` | **River network topology** (adjacency, morphology) |
| `DTM.asc` + related | Digital terrain model, drainage areas, flow direction |
| `landcover.asc` | Land cover classification raster |
| `Covariates.mat` | Processed environmental covariates per site |

### Feasibility for Mac laptop

| Concern | Assessment |
|---------|-----------|
| **trophiCH metaweb size** | 1.1M interactions as CSV edge list. Estimated ~50-100 MB. Loading into Julia DataFrame is trivial. |
| **Adjacency matrix** | A 23,151 x 23,151 dense matrix = ~4.3 GB. **WOULD EXCEED RAM as dense matrix.** Must use sparse representation. With 1.1M nonzero entries in a 23k x 23k matrix (density ~0.2%), a sparse matrix uses ~25 MB. **Feasible as sparse.** |
| **Local food web construction** | Overlay site species lists onto metaweb to get realized local food web per site. With 73 sites and ~50-200 genera per site, each local web is small (50-200 nodes). Trivially feasible. |
| **Network metrics** | K-core, eigenvalues, robustness curves on 50-200 node local webs: seconds per web. 73 sites x seconds = minutes total. |
| **River network topology** | 61-73 nodes (sites). Trivially small graph. |
| **Verdict** | **FEASIBLE on laptop, but requires preprocessing pipeline** |

### Critical preprocessing steps required

1. **Taxonomic alignment.** The trophiCH metaweb uses species-level names. The Blackman eDNA data uses genus-level identifications. The Machler data uses EPT genera only (mayflies, stoneflies, caddisflies). You must match eDNA genera to trophiCH species, likely by aggregating the metaweb to genus level. This is doable but requires a taxonomic lookup step.

2. **Constructing local food webs.** For each of the 73 sites:
   - Get the genus list from `River_DNA.csv` or `GenusData.m`
   - Find all species in trophiCH belonging to those genera
   - Extract the subgraph of the metaweb induced by those species
   - This produces a realized local food web per site

3. **River network as connectivity graph.** The `ThurData.m` MATLAB file contains river network topology. It would need to be converted to a Julia-readable format (CSV or JLD2). Alternatively, construct connectivity from site coordinates + river network GIS using flow-distance.

4. **Data format conversion.** The Machler data is in MATLAB (.m) format. Would need MATLAB or Octave to extract, or manual conversion to CSV. The Blackman data is already in CSV.

### What you CAN do right now (realistic pipeline)

**Using only the Blackman et al. 2022 data (RiverDNA GitHub):**

| Step | Input | Output | Feasible? |
|------|-------|--------|-----------|
| Load site x genus matrix | `River_DNA.csv` | 73 x N_genera presence/absence | Yes, CSV |
| Load consumer-resource matrix | `DMat.csv` + `Link.csv` | Food web edge list | Yes, CSV |
| Construct local food webs | Overlay genus lists onto DMat | 73 local food web adjacency matrices | Yes, straightforward |
| Compute Scale I metrics | Local food webs | Connectance, k-core, R50, eigenvalues per site | Yes |
| Construct river connectivity | Need site coordinates (from Machler) + river network | 73 x 73 connectivity matrix | Moderate effort |
| Compute Scale II metrics | Connectivity matrix | Source/sink/stepping-stone per site | Yes |
| Cross-scale synthesis | Fragility x centrality | Synthesis table, categories | Yes |

**The Blackman data is the most immediately usable.** It provides:
- A site x species matrix already constructed
- A consumer-resource food web already built
- Functional feeding group classifications
- All in CSV format, ready to load

**The gap:** Site coordinates and river network topology are in the Machler dataset (MATLAB format), not in the Blackman GitHub repo. You would need to either (a) extract coordinates from the Machler MATLAB files, or (b) obtain them from the Biodiversity Exploratories infrastructure.

### Bottom line for trophiCH / Swiss rivers

| Aspect | Verdict |
|--------|---------|
| Scale I (local trophic) | **GOOD.** Real food web data at 73 sites, genus-level resolution. Local webs constructible from metaweb + eDNA. Consumer-resource matrix already built (Blackman). |
| Scale II (connectivity) | **MODERATE.** River network topology exists in MATLAB format (Machler). Would need format conversion. Alternatively, construct from coordinates + stream order. |
| Scale III (cross-scale) | **GOOD.** 73 sites >> 5, enabling proper z-scoring. Real variation in community composition across sites. |
| Preprocessing effort | **MODERATE.** 1-2 days to build the data pipeline: taxonomic alignment, local web construction, coordinate extraction, connectivity matrix construction. |
| Overall | **Feasible on laptop. Requires a preprocessing pipeline but all data is open access and computationally tractable. The Blackman RiverDNA GitHub repo is the most immediately usable starting point.** |

---

## Comparative Summary

| Criterion | GBR | Swiss Rivers |
|-----------|-----|-------------|
| **Connectivity data** | Superb (3,806 reefs, real dispersal) | Good (river network, needs construction) |
| **Food web data** | Poor (single 32-group model for whole GBR) | Good (73 sites, genus-level, consumer-resource matrix) |
| **Site-level variation** | None (identical food web everywhere) | Real (different species assemblages per site) |
| **Multi-scale integration** | Weak (Scale II only) | Strong (Scale I + II + III all viable) |
| **Preprocessing effort** | Low (download + load) | Moderate (1-2 days pipeline) |
| **Laptop feasibility** | Yes (process one network at a time) | Yes (sparse metaweb, small local webs) |
| **Figure potential** | Good maps, connectivity plots | Good maps, food web variation, synthesis grid |
| **Financial narrative** | Compelling (AUD $56-95B) | Moderate (hydropower, water supply) |

---

## Recommendation

**The Swiss river system is the more feasible and scientifically stronger second case study for the full multi-scale pipeline.** It provides real site-level food web variation (the GBR does not), which is essential for demonstrating Scale I + Scale III.

However, the GBR connectivity data could be used as a **Scale II showcase** alongside the Caribbean case study, demonstrating that the framework handles both 46-unit and 3,806-unit connectivity networks. This would not require food web data at all; it would focus purely on regional connectivity analysis (source/sink/stepping-stone classification, node removal impact, connectivity role maps).

**Pragmatic path forward:**
1. **Primary second case study:** Swiss rivers (Blackman RiverDNA data + Machler coordinates). Full 3-scale pipeline. ~1-2 days preprocessing.
2. **Scale II extension:** GBR connectivity (Zenodo download). Connectivity analysis only (no food web). Demonstrates scalability.
3. **Stretch goal:** If GBR Ecopath model is accessible, apply it uniformly and show how identical local structure + variable connectivity position produces different systemic risk profiles. This is scientifically valid (the contribution comes from connectivity position, not local variation) but weaker than having genuine local variation.
