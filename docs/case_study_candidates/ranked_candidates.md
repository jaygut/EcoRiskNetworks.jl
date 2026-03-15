# Second Case Study Candidates for EcoRiskNetworks.jl

**Date:** 2026-03-15
**Purpose:** Identify the highest-leverage second case study to complement the Greater Antilles reef demonstration and establish credibility for multi-scale ecological network risk analysis.

## Strategic Rationale

The current Greater Antilles case study demonstrates Scale I (local trophic analysis) convincingly but has three structural limitations:

1. **Synthetic connectivity data.** The 46-unit reef network is fabricated, not derived from real dispersal measurements. Scale II (regional connectivity) is the framework's differentiator, yet it rests on simulated data.
2. **Three nearly identical webs from one dataset.** Cayman, Cuba, and Jamaica share the same 265-guild template (connectance 0.054-0.059). This is within-system replication, not cross-system comparison. N=3 forces the rank-percentile fallback in fragility z-scoring.
3. **Marine tropical niche limits audience reach.** Central bankers, reinsurers, and TNFD practitioners need evidence that the framework generalizes beyond Caribbean coral reefs.

A second case study must provide: **real spatial connectivity data**, a **different ecosystem type**, **5+ spatially distinct sites**, ideally a **documented regime shift**, and **clear financial exposure**.

---

## Consolidated Top 5 Rankings

Synthesized from three independent deep searches across terrestrial food web + spatial data, marine/freshwater spatial ecology, and regime shifts + financial exposure.

---

### RANK 1: Great Barrier Reef, Australia

| Criterion | Assessment |
|-----------|-----------|
| **Ecosystem type** | Tropical coral reef (marine) |
| **Food web data** | 32 functional groups, Ecopath model (Gribble 2003, Queensland DPI). Additional models by Gurney et al. 2019 (Ecological Modelling) |
| **Spatial connectivity** | ~3,800 individual reefs with larval connectivity matrices from Hock et al. 2017 (PLOS Biology). **Open access on Zenodo (doi:10.5281/zenodo.1017925)**. 208 connectivity networks varying by taxa and season |
| **Regime shift** | Mass bleaching events (1998, 2002, 2016, 2017, 2020, 2022, 2024). Coral-to-algae phase shifts documented. Crown-of-thorns outbreaks |
| **Financial exposure** | AUD $56-95 billion total asset value. $6.4 billion/year economic contribution. 64,000 jobs. Tourism losses >$1B during bleaching |
| **Data accessibility** | Connectivity matrices **fully open** (Zenodo). Ecopath models in publications. AIMS Long-Term Monitoring Program data public |
| **Spatial units** | ~3,800 reefs (vs. 46 in current Caribbean case study) |

**Why #1:** The combination of open-access connectivity matrices for 3,800 reefs with available Ecopath food web models is unmatched. Demonstrates framework scalability (46 units to 3,800). The bleaching regime shift is independent of (but complementary to) the Caribbean overfishing narrative. Financial exposure ($56-95B) dwarfs all other candidates. The connectivity data format (source-sink matrices on Zenodo) is directly analogous to how EcoRiskNetworks.jl ingests dispersal data.

**Limitation:** Still marine/coral reef. Does not address the "does this work on terrestrial systems?" question. Food web is at functional-group level (32 groups), coarser than Caribbean guilds (265).

**Key references:**
- Hock et al. (2017) "Connectivity and systemic resilience of the GBR" *PLOS Biology* 15(11):e2003355
- Gribble (2003) GBR Ecopath model, Queensland DPI
- Kininmonth et al. (2010) "Topology of GBR connectivity" *Theoretical Ecology*

**Key data to download:**
- `https://zenodo.org/record/1017925` (connectivity matrices)
- AIMS LTMP: `https://www.aims.gov.au/research-topics/monitoring-and-discovery/monitoring-great-barrier-reef`

---

### RANK 2: Northwest Atlantic Cod Collapse (Scotian Shelf / Newfoundland)

| Criterion | Assessment |
|-----------|-----------|
| **Ecosystem type** | Temperate continental shelf (marine) |
| **Food web data** | Multiple Ecopath models on EcoBase (ecobase.ecopath.org). Bundy (2005): ~30 trophic groups, before and after collapse. Frank et al. (2005) 4-level trophic cascade time series |
| **Regime shift** | **Gold standard.** Cod biomass collapsed >99% in 1992. System flipped to invertebrate-dominated state. No recovery after 30+ years. Genuine hysteresis. Frank et al. 2005 (*Science*) |
| **Financial exposure** | CAD $3 billion in government aid. 30,000-40,000 direct job losses. 10% provincial population decline. Pre-moratorium revenue ~CAD $500M/year. Largest mass layoff in Canadian history |
| **Hindcasting potential** | **Perfect.** Tipping point occurred 1992. Decades of pre-collapse survey data. EWS retrospectively detected in multiple studies |
| **Data accessibility** | DFO data publicly available. EcoBase models downloadable. Frank et al. time series in supplementary materials |
| **Spatial units** | DFO stock assessment areas (2J3KL, 3NO, 3Ps, 4VsW, 4X) provide ~5-8 spatial units. Larval connectivity less formalized |

**Why #2:** The strongest hindcasting validation candidate in existence. If the framework can show that network-based indicators were deteriorating before the 1992 collapse, it proves the core thesis: spectral analysis detects approaching tipping points that conventional monitoring misses. The $3B economic impact is precisely quantified and attributable. The Ecopath models on EcoBase are downloadable and directly convertible to EcoRiskNetworks.jl adjacency format.

**Limitation:** Spatial connectivity is the weak point. DFO stock assessment areas provide coarse spatial structure (~5-8 units), and larval connectivity matrices are less formalized than reef systems. This means Scale II analysis would be less compelling than for the GBR.

**Key references:**
- Frank et al. (2005) "Trophic Cascades in a Formerly Cod-Dominated Ecosystem" *Science* 308:1621-1623
- Bundy (2005) Scotian Shelf Ecopath models (on EcoBase)
- Hamilton & Butler (2001) social/economic impact analysis

**Key data:**
- EcoBase: `https://ecobase.ecopath.org`
- DFO survey data: `https://www.dfo-mpo.gc.ca/`

---

### RANK 3: Swiss River Networks (Thur Catchment + trophiCH Metaweb)

| Criterion | Assessment |
|-----------|-----------|
| **Ecosystem type** | Freshwater river network (terrestrial/aquatic) |
| **Food web data** | trophiCH metaweb: **23,002 species, 1,107,253 trophic interactions** for all of Switzerland. Published 2025 in *Scientific Data*. Site-specific communities from eDNA at 61-73 sites. Realized local food webs constructible by overlaying metaweb onto site species lists |
| **Spatial connectivity** | Dendritic river network topology provides inherent, exact connectivity (flow-connected vs. Euclidean). Stream order, drainage area, network centrality all characterized |
| **Regime shift** | No single dramatic tipping point, but strong degradation gradients (agricultural vs. forested catchments). Hydropower dams, pesticide pollution, urbanization impacts documented |
| **Financial exposure** | Swiss freshwater underpins hydropower (60% of Swiss electricity), drinking water supply, agriculture, flood protection |
| **Data accessibility** | **Fully open access.** trophiCH on EnviDat. eDNA data in published supplements. River network GIS from Swiss FOEN |
| **Spatial units** | 61-73 sampling sites across the dendritic network |

**Why #3:** The strongest non-marine candidate. The trophiCH metaweb is the most comprehensive national food web ever published (23k species, 1.1M interactions). The dendritic river network provides a fundamentally different connectivity structure from marine dispersal (exact topology, not probabilistic). All data fully open access. 61-73 sites comfortably exceeds the N=5 threshold for z-scoring. Demonstrates the framework works on freshwater systems with a completely different spatial architecture.

**Limitation:** No sharp regime shift to hindcast. The degradation gradient serves the analytical purpose but lacks the dramatic narrative of the cod collapse or coral bleaching. Financial exposure is substantial but diffuse (hydropower, water supply) rather than concentrated (fisheries collapse, tourism loss).

**Key references:**
- Reji Chacko et al. (2025) "trophiCH: a Swiss foodweb" *Scientific Data*. DOI: 10.1038/s41597-025-05487-7
- Machler et al. (2020) "Biodiversity across dendritic river networks" *Nature Communications*. DOI: 10.1038/s41467-020-17337-8
- Blackman et al. (2022) "Food web characteristics" *Communications Biology*. DOI: 10.1038/s42003-022-03216-z

**Key data:**
- trophiCH: `https://www.envidat.ch/dataset/trophich-a-swiss-foodweb`
- Swiss river network GIS: Federal Office for the Environment (FOEN)

---

### RANK 4: Santa Barbara Channel Kelp Forests, California

| Criterion | Assessment |
|-----------|-----------|
| **Ecosystem type** | Temperate kelp forest (marine) |
| **Food web data** | **1,098 species, 21,956 trophic links** including parasites. Morton et al. 2021 (*Scientific Data*). **Open access on Dryad (doi:10.25349/D9JG70)**. Highest-resolution published marine food web |
| **Spatial connectivity** | SBC LTER provides spatial kelp patch dynamics at ~11 mainland reef sites plus Channel Islands. Spore dispersal kernels (Wanner et al. 2024). Larval dispersal probability matrices (White et al.). EDI data package (knb-lter-sbc.162.1) |
| **Regime shift** | Kelp-to-urchin-barren transitions driven by 2014-2016 marine heatwave ("the blob"), sea urchin grazing, loss of sunflower sea star |
| **Financial exposure** | Regional commercial fisheries ~$50.5M (2013). Global kelp forest fisheries ~$500B. California marine recreation substantial |
| **Data accessibility** | **Fully open access.** Food web on Dryad. SBC LTER data portal public. EDI data packages |
| **Spatial units** | ~20-30 sites (11 LTER mainland reefs + ~5 Channel Islands with sub-reefs) |

**Why #4:** Offers the highest-resolution food web of any candidate (1,098 species vs. 265 guilds in Caribbean, 32 groups in GBR). Demonstrates the framework handles fine-grained trophic resolution. The kelp-to-urchin-barren regime shift is ecologically distinct from coral bleaching. All data fully open access on Dryad and LTER portals.

**Limitation:** Fewer spatial units (~20-30) than GBR (3,800) or Swiss rivers (61-73). Financial exposure is modest compared to GBR ($50M vs. $6.4B/year). The system is still marine, though temperate kelp is ecologically very different from tropical reef.

**Key references:**
- Morton et al. (2021) "A food web including parasites for kelp forests" *Scientific Data* 8:99. DOI: 10.25349/D9JG70
- Wanner et al. (2024) "Dispersal synchronization among giant kelp forests" *Ecology*
- SBC LTER: `https://sbclter.msi.ucsb.edu/`

---

### RANK 5: Baltic Sea Cod-Sprat Regime Shift

| Criterion | Assessment |
|-----------|-----------|
| **Ecosystem type** | Semi-enclosed brackish sea (marine) |
| **Food web data** | Multiple Ecopath models on EcoBase. Tomczak et al. (2013, *PLOS ONE*): ecological network indicators computed through the regime shift. Bauer et al. (2019, *Ambio*): Ecopath + Ecosim + Ecospace (spatial module). Harvey et al. (2003): EwE model demonstrating trophic cascades |
| **Regime shift** | Well-documented 1980s shift from cod-dominated to sprat-dominated state. Driven by overfishing + eutrophication + salinity decline. Tomczak et al. directly showed network indicators tracking the transition |
| **Financial exposure** | Fisheries: 1.4-3.6 billion EUR/year. Recreation value: ~9 billion EUR/year lost to eutrophication. Freight/passenger transport: ~7.5 billion EUR |
| **Data accessibility** | HELCOM data largely open. EcoBase models downloadable. ICES data portals provide fish stock assessments |
| **Spatial units** | 13-17 natural sub-basins; ICES statistical rectangles provide finer resolution |

**Why #5:** Tomczak et al. (2013) already demonstrated that ecological network indicators track the Baltic regime shift, providing direct methodological validation for the EcoRiskNetworks.jl approach. The Ecospace spatial module (Bauer et al. 2019) provides integrated food web + spatial analysis. Multiple well-characterized sub-basins provide natural spatial units for cross-site comparison.

**Limitation:** No single published connectivity matrix (unlike GBR's Zenodo dataset). Spatial connectivity would need to be constructed from hydrodynamic models or sub-basin exchange rates. Geographic narrative limited to Northern Europe.

**Key references:**
- Tomczak et al. (2013) "Ecological Network Indicators of Ecosystem Status and Change in the Baltic Sea" *PLOS ONE*
- Bauer et al. (2019) "Future Baltic Sea food web" *Ambio*
- Casini et al. regime shift documentation

---

## Strategic Recommendation

### Primary recommendation: Great Barrier Reef

The GBR is the highest-leverage choice for three reasons:
1. **Scale demonstration:** 3,800 reefs vs. 46 units proves the framework scales
2. **Real connectivity data on Zenodo:** eliminates the synthetic-data weakness
3. **Financial magnitude:** AUD $56-95B makes the nature-risk argument undeniable

### Complementary pairing strategy

The strongest possible two-case-study package would be:

| Case Study | What it demonstrates |
|-----------|---------------------|
| **Greater Antilles reefs** (existing) | Proof-of-concept with full 11-figure pipeline |
| **Great Barrier Reef** (new) | Scale, real connectivity data, bleaching regime shift, massive financial exposure |

If a **terrestrial/freshwater** dimension is essential for audience reach, add:

| Case Study | What it adds |
|-----------|-------------|
| **Swiss River Networks** | Different ecosystem type, different connectivity structure (dendritic), 23k-species metaweb, European financial relevance |

### The "killer combination" (if resources permit)

A three-case-study framework paper:
1. **Caribbean reefs** (tropical marine, overfishing/hurricane tipping points)
2. **Great Barrier Reef** (tropical marine at scale, bleaching tipping points, real connectivity)
3. **Swiss rivers** (freshwater, dendritic connectivity, anthropogenic degradation gradients)

This combination demonstrates: marine AND freshwater; tropical AND temperate; oceanic AND dendritic connectivity; 46 AND 3,800 spatial units; regime shift AND degradation gradient. No existing framework in the literature achieves this breadth.

---

## Data Acquisition Priority List

| Priority | Dataset | Source | Format | Status |
|----------|---------|--------|--------|--------|
| 1 | GBR connectivity matrices | Zenodo 1017925 | Source-sink CSV | Ready to download |
| 2 | GBR Ecopath model | Queensland DPI / EcoBase | EwE format | Available |
| 3 | trophiCH metaweb | EnviDat | Species interaction matrix | Ready to download |
| 4 | Thur catchment eDNA communities | Machler et al. 2020 supplements | CSV | Published |
| 5 | Swiss river network GIS | FOEN | Shapefile | Public |
| 6 | Scotian Shelf Ecopath models | EcoBase | EwE format | Downloadable |
| 7 | SBC kelp forest food web | Dryad 10.25349/D9JG70 | CSV | Ready to download |
