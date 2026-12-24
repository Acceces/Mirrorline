# Map textures

Built by `tools/planet_maps.py` from public-domain sources (downloaded 2026-12-24):

| Texture | Source | Saved as |
|---|---|---|
| `earth_land.webp`, coastline in `earth_relief.webp` | Natural Earth, "Natural Earth I with Shaded Relief" 1:50m (https://naturalearth.s3.amazonaws.com/50m_raster/NE1_50M_SR.zip) | `ne1.zip` |
| `earth_relief.webp` (slopes) | NOAA NGDC, ETOPO5 elevation (https://www.ngdc.noaa.gov/mgg/global/relief/ETOPO5/TOPO/ETOPO5/ETOPO5.DAT) | `etopo5.dat` |
| `earth_lights.webp` | NASA Earth Observatory, Black Marble 2016 (https://assets.science.nasa.gov/content/dam/science/esd/eo/images/imagerecords/144000/144898/BlackMarble_2016_3km.jpg) | `night.jpg` |
| `moon_land.webp` | NASA SVS, CGI Moon Kit, LRO camera colours (https://assets.science.nasa.gov/content/dam/science/cds/svs/a000000/a004700/a004720/lroc_color_poles_4k.tif) | `moon.tif` |
| `moon_relief.webp` | NASA PDS, LRO LOLA heights (https://pds-geosciences.wustl.edu/lro/lro-l-lola-3-rdr-v1/lrolol_1xxx/data/lola_gdr/cylindrical/img/ldem_16.img) | `ldem_16.img` |
| `mars_land.webp` | NASA / USGS, Viking colorized mosaic MDIM 2.1, 1 km (https://astrogeology.usgs.gov/ckan/dataset/7131d503-cdc9-45a5-8f83-5126c0fd397e/resource/5ea881c6-01b3-41fa-a7af-42d2131b54f1/download/mars_viking_mdim21_clrmosaic_1km.jpg); its falsely blue dark ground recoloured | `mars.jpg` |
| `mars_relief.webp` | NASA PDS, MGS MOLA heights (https://pds-geosciences.wustl.edu/mgs/mgs-m-mola-5-megdr-l3-v1/mgsl_300x/meg016/megt90n000eb.img) | `megt90n000eb.img` |

To rebuild: put them in one folder under the names in the last column and run
`tools/planet_maps.py <folder> [earth] [moon] [mars]`.
