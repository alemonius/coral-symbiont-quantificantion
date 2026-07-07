// ============================================================
// Export Red Channel (C=0) as .tif for counting
// Applies per-image brightness scaling: max = actual max + 1000
// ============================================================

inputDir = getDirectory("Select folder containing .czi files");
outputDir = inputDir + "red_channel_tifs/";

if (!File.exists(outputDir)) {
    File.makeDirectory(outputDir);
}

fileList = getFileList(inputDir);
nCZI = 0;
for (i = 0; i < fileList.length; i++) {
    if (endsWith(toLowerCase(fileList[i]), ".czi")) nCZI++;
}

if (nCZI == 0) exit("No .czi files found.");

setBatchMode(true);
fileIndex = 0;

for (i = 0; i < fileList.length; i++) {
    filename = fileList[i];
    if (!endsWith(toLowerCase(filename), ".czi")) continue;

    fileIndex++;
    showProgress(fileIndex, nCZI);
    showStatus("Exporting " + fileIndex + " of " + nCZI + ": " + filename);

    filepath = inputDir + filename;

    run("Bio-Formats Importer", "open=[" + filepath + "] autoscale color_mode=Default split_channels view=Hyperstack stack_order=XYCZT");

    // Find C=0 (red channel)
    redTitle = "";
    allTitles = getList("image.titles");
    for (t = 0; t < allTitles.length; t++) {
        if (indexOf(allTitles[t], "C=0") >= 0) {
            redTitle = allTitles[t];
        }
    }

    // Close other channels
    for (t = 0; t < allTitles.length; t++) {
        if (allTitles[t] != redTitle) {
            selectWindow(allTitles[t]);
            close();
        }
    }

    if (redTitle == "") {
        run("Close All");
        continue;
    }

    selectWindow(redTitle);

    // --- Per-image brightness scaling: min=0, max=actual max + 1000 ---
    // This keeps bright symbionts visible while pushing dim empty-larva
    // background down, preventing contrast stretching on empty images
    getRawStatistics(nPixels, mean, min, max);
    setMinAndMax(0, max + 100);

    // Apply the display scaling to pixel values then convert to 8-bit
    // (Cellpose works best with 8-bit input)
    run("Apply LUT");
    run("8-bit");

    // Save as .tif
    baseName = replace(filename, ".czi", "");
    saveAs("Tiff", outputDir + baseName + "_C0.tif");
    close();
}

setBatchMode(false);
showMessage("Export Complete", "Brightness-adjusted red channel .tif files saved to:\n" + outputDir);
