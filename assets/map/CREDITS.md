# Map textures

Built by `tools/earth_maps.py` from three public-domain sources (downloaded 2026-12-24):

| Texture | Source |
|---|---|
| `earth_land.webp`, coastline in `earth_relief.png` | Natural Earth, "Natural Earth I with Shaded Relief" 1:50m (`NE1_50M_SR.zip`, https://naturalearth.s3.amazonaws.com/50m_raster/NE1_50M_SR.zip) |
| `earth_relief.png` (slopes) | NOAA NGDC, ETOPO5 5-minute gridded elevation (`ETOPO5.DAT`, https://www.ngdc.noaa.gov/mgg/global/relief/ETOPO5/TOPO/ETOPO5/ETOPO5.DAT) |
| `earth_lights.webp` | NASA Earth Observatory, Black Marble 2016 (`BlackMarble_2016_3km.jpg`, https://assets.science.nasa.gov/content/dam/science/esd/eo/images/imagerecords/144000/144898/BlackMarble_2016_3km.jpg) |

To rebuild: put them in one folder as `ne1.zip`, `etopo5.dat` and `night.jpg` and run
`tools/earth_maps.py <folder>`.
