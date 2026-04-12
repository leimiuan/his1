Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$dataDir = Join-Path $root 'data'

$depts = @(
    @{ id = 'DEPT01'; name = 'InternalMed' },
    @{ id = 'DEPT02'; name = 'Surgery' },
    @{ id = 'DEPT03'; name = 'NeuroMed' },
    @{ id = 'DEPT04'; name = 'ICU' },
    @{ id = 'DEPT05'; name = 'Pediatrics' },
    @{ id = 'DEPT06'; name = 'Ortho' },
    @{ id = 'DEPT07'; name = 'Imaging' },
    @{ id = 'DEPT08'; name = 'Pharmacy' }
)

$male = [string][char]0x7537
$female = [string][char]0x5973
$doctorPrefix = ([string][char]0x533B) + ([char]0x751F)
$inpatientPrefix = ([string][char]0x4F4F) + ([char]0x9662) + ([char]0x60A3) + ([char]0x8005)
$outpatientPrefix = ([string][char]0x95E8) + ([char]0x8BCA) + ([char]0x60A3) + ([char]0x8005)

$outpatientNamePool = @()
for ($i = 1; $i -le 90; $i++) {
    $outpatientNamePool += ("{0}{1:D3}" -f $outpatientPrefix, $i)
}

$medicineRows = @(
    @('M001','Aspirin','BayerAspirin','AcetylsalicylicAcid','12.00','320'),
    @('M002','Paracetamol','Tylenol','Acetaminophen','9.50','280'),
    @('M003','Ibuprofen','Fenbid','NSAID_Ibuprofen','15.00','260'),
    @('M004','Amoxicillin','Amoxil','PenicillinDerivative','23.00','200'),
    @('M005','Cefuroxime','Zinnat','Cephalosporin2','35.00','180'),
    @('M006','Levofloxacin','Levaquin','Fluoroquinolone','29.00','170'),
    @('M007','Omeprazole','Losec','PPI','18.00','210'),
    @('M008','Pantoprazole','Pantoloc','AcidReducer','21.00','160'),
    @('M009','Metformin','Glucophage','Biguanide','16.00','240'),
    @('M010','Glimepiride','Amaryl','Sulfonylurea','28.00','120'),
    @('M011','Valsartan','Diovan','ARB','31.00','150'),
    @('M012','Amlodipine','Norvasc','CCB','24.00','190'),
    @('M013','Nitroglycerin','Nitrostat','Nitrate','14.00','130'),
    @('M014','Atorvastatin','Lipitor','Statin','42.00','140'),
    @('M015','Rosuvastatin','Crestor','StrongStatin','49.00','110'),
    @('M016','LMWH','Clexane','HeparinLowMolecular','56.00','95'),
    @('M017','Epinephrine','AdrenalineInj','Pressor','68.00','40'),
    @('M018','Furosemide','Lasix','Diuretic','19.00','175'),
    @('M019','Clopidogrel','Plavix','AntiPlatelet','34.00','125'),
    @('M020','Budesonide','Pulmicort','NebulizedSteroid','42.00','88'),
    @('M021','Glucose','DextroseInj','SugarWater','6.00','520'),
    @('M022','SodiumChloride','NormalSaline','NS','5.00','600'),
    @('M023','Methylprednisolone','SoluMedrol','Glucocorticoid','73.00','70'),
    @('M024','Ceftriaxone','Rocephin','Cephalosporin3','38.00','155'),
    @('M025','Dopamine','DopamineInj','Vasoactive','78.00','55'),
    @('M026','Metronidazole','Flagyl','AnaerobicAntiInf','13.00','180'),
    @('M027','AminoAcidCompound','AminoInfusion','NutritionFluid','65.00','90'),
    @('M028','AspartInsulin','NovoRapid','RapidInsulin','98.00','60'),
    @('M029','Iohexol','Omnipaque','CTContrastAgent','115.00','36'),
    @('M030','Acetylcysteine','Fluimucil','Mucolytic','27.00','145')
)

# 1) departments
$departmentLines = @('DeptID`tDeptName')
foreach ($d in $depts) {
    $departmentLines += ("{0}`t{1}" -f $d.id, $d.name)
}
Set-Content -Path (Join-Path $dataDir 'departments.txt') -Value $departmentLines -Encoding utf8

# 2) doctors + dept mapping
$doctorLines = @('DoctorID`tDoctorName`tDeptID`tLevel')
$doctors = @()
$deptDoctors = @{}
$doctorIdx = 1
for ($di = 0; $di -lt $depts.Count; $di++) {
    $dept = $depts[$di]
    $deptDoctors[$dept.id] = @()
    for ($k = 0; $k -lt 4; $k++) {
        $doctorId = ('D{0:D3}' -f $doctorIdx)
        $doctorName = ("{0}{1:D3}" -f $doctorPrefix, $doctorIdx)
        $level = if ($k -lt 1) { 4 } elseif ($k -lt 2) { 3 } else { 2 }
        $doctorLines += ("{0}`t{1}`t{2}`t{3}" -f $doctorId, $doctorName, $dept.id, $level)
        $row = [PSCustomObject]@{ id = $doctorId; name = $doctorName; dept = $dept.id }
        $doctors += $row
        $deptDoctors[$dept.id] += $doctorId
        $doctorIdx++
    }
}
Set-Content -Path (Join-Path $dataDir 'doctors.txt') -Value $doctorLines -Encoding utf8

# 3) beds + inpatients (6 beds/dept, 4 occupied/dept, 2 empty/dept)
$bedLines = @('BedID`tDeptID`tOccupied`tDailyFee`tPatientID')
$inpatientLines = @('PatientID`tName`tAge`tGender`tType`tInsurance`tBalance`tDeposit`tAdmissionDate`tBedID`tAttendingDoctor`tResidentDoctor')
$inpatients = @()
$globalInpatientIdx = 1
$admitDates = @('2026-04-12','2026-04-11','2026-04-10','2026-04-09')

for ($di = 0; $di -lt $depts.Count; $di++) {
    $dept = $depts[$di]
    $deptNum = $di + 1
    $baseFee = if ($dept.id -eq 'DEPT04') { 1200.00 } else { 160.00 + ($di * 10) }

    for ($b = 1; $b -le 6; $b++) {
        $bedPrefix = if ($dept.id -eq 'DEPT04' -and $b -le 2) { 'U' } else { 'B' }
        $bedId = ('{0}{1:D2}{2:D2}' -f $bedPrefix, $deptNum, $b)
        $occupied = if ($b -le 4) { 1 } else { 0 }
        $patientId = 'N/A'

        if ($occupied -eq 1) {
            $patientId = ('PIN260412{0:D3}' -f $globalInpatientIdx)
            $name = ("{0}{1:D3}" -f $inpatientPrefix, $globalInpatientIdx)
            $age = 22 + (($globalInpatientIdx * 3) % 57)
            $gender = if (($globalInpatientIdx % 2) -eq 0) { $female } else { $male }
            $insurance = $globalInpatientIdx % 3
            $balance = [math]::Round((520 + (($globalInpatientIdx * 17) % 680)), 2)
            $deposit = [math]::Round((2100 + (($globalInpatientIdx * 29) % 1400)), 2)
            $admissionDate = $admitDates[($globalInpatientIdx - 1) % $admitDates.Count]
            $attending = $deptDoctors[$dept.id][0]
            $resident = $deptDoctors[$dept.id][1]

            $inpatientLines += ("{0}`t{1}`t{2}`t{3}`tI`t{4}`t{5:F2}`t{6:F2}`t{7}`t{8}`t{9}`t{10}" -f `
                $patientId, $name, $age, $gender, $insurance, $balance, $deposit, $admissionDate, $bedId, $attending, $resident)

            $inpatients += [PSCustomObject]@{
                id = $patientId
                dept = $dept.id
                bed = $bedId
                attending = $attending
                resident = $resident
                date = $admissionDate
            }
            $globalInpatientIdx++
        }

        $bedLines += ("{0}`t{1}`t{2}`t{3:F2}`t{4}" -f $bedId, $dept.id, $occupied, $baseFee, $patientId)
    }
}
Set-Content -Path (Join-Path $dataDir 'beds.txt') -Value $bedLines -Encoding utf8
Set-Content -Path (Join-Path $dataDir 'inpatients.txt') -Value $inpatientLines -Encoding utf8

# 4) outpatients (120)
$outpatientLines = @('PatientID`tName`tAge`tGender`tType`tInsurance`tBalance')
$outpatients = @()
for ($i = 1; $i -le 120; $i++) {
    $patientId = ('PO260412{0:D3}' -f $i)
    $name = $outpatientNamePool[($i - 1) % $outpatientNamePool.Count]
    $age = 18 + (($i * 5) % 63)
    $gender = if (($i % 2) -eq 0) { $female } else { $male }
    $insurance = $i % 3
    $balance = [math]::Round((80 + (($i * 13) % 920)), 2)
    $outpatientLines += ("{0}`t{1}`t{2}`t{3}`tO`t{4}`t{5:F2}" -f $patientId, $name, $age, $gender, $insurance, $balance)
    $outpatients += [PSCustomObject]@{ id = $patientId }
}
Set-Content -Path (Join-Path $dataDir 'outpatients.txt') -Value $outpatientLines -Encoding utf8

# 5) medicines (30)
$medicineLines = @('MedID`tCommonName`tTradeName`tAliasName`tPrice`tStock')
foreach ($m in $medicineRows) {
    $medicineLines += ($m -join "`t")
}
Set-Content -Path (Join-Path $dataDir 'medicines.txt') -Value $medicineLines -Encoding utf8

# 6) schedules
$scheduleLines = @('Date`tSlot`tDeptID`tDoctorID')
foreach ($date in @('2026-04-12','2026-04-13')) {
    foreach ($d in $depts) {
        $opDoc = $deptDoctors[$d.id][0]
        $emDoc = $deptDoctors[$d.id][1]
        $scheduleLines += ("{0}`tOP`t{1}`t{2}" -f $date, $d.id, $opDoc)
        $scheduleLines += ("{0}`tEM`t{1}`t{2}" -f $date, $d.id, $emDoc)
    }
}
Set-Content -Path (Join-Path $dataDir 'schedules.txt') -Value $scheduleLines -Encoding utf8

# 7) records (>=180, current 264)
$recordLines = @('RecordID`tPatientID`tSourceID`tTypeCode`tDate`tQueue`tStatus`tDescription`tTotal`tInsuranceCovered`tPersonalPaid')
$recordIndex = 1

function Add-RecordLine {
    param(
        [string]$patientId,
        [string]$doctorId,
        [int]$typeCode,
        [string]$date,
        [int]$queue,
        [int]$status,
        [string]$desc,
        [double]$total,
        [double]$ins,
        [double]$personal
    )
    $rid = ('REC20260412{0:D4}' -f $script:recordIndex)
    $script:recordLines += ("{0}`t{1}`t{2}`t{3}`t{4}`t{5}`t{6}`t{7}`t{8:F2}`t{9:F2}`t{10:F2}" -f `
        $rid, $patientId, $doctorId, $typeCode, $date, $queue, $status, $desc, $total, $ins, $personal)
    $script:recordIndex++
}

for ($i = 0; $i -lt $outpatients.Count; $i++) {
    $doc = $doctors[$i % $doctors.Count].id
    $queue = ($i % 30) + 1
    Add-RecordLine -patientId $outpatients[$i].id -doctorId $doc -typeCode 1 -date '2026-04-12' -queue $queue -status 1 -desc 'OP_REG|DONE' -total 10.0 -ins 7.0 -personal 3.0
}

for ($i = 0; $i -lt 80; $i++) {
    $doc = $doctors[($i + 7) % $doctors.Count].id
    $queue = ($i % 18) + 1
    $medId = ('M{0:D3}' -f ((($i % 30) + 1)))
    Add-RecordLine -patientId $outpatients[$i].id -doctorId $doc -typeCode 2 -date '2026-04-12' -queue $queue -status 1 -desc ("RX|{0}|QTY:1|DONE" -f $medId) -total 28.0 -ins 14.0 -personal 14.0
}

for ($i = 0; $i -lt $inpatients.Count; $i++) {
    $p = $inpatients[$i]
    Add-RecordLine -patientId $p.id -doctorId $p.attending -typeCode 4 -date $p.date -queue 0 -status 1 -desc ("ADM|{0}|OK" -f $p.bed) -total 50.0 -ins 25.0 -personal 25.0
}

for ($i = 0; $i -lt $inpatients.Count; $i++) {
    $p = $inpatients[$i]
    Add-RecordLine -patientId $p.id -doctorId $p.resident -typeCode 6 -date '2026-04-12' -queue 0 -status 1 -desc ("BEDFEE|{0}|DAY1" -f $p.bed) -total 180.0 -ins 90.0 -personal 90.0
}

Set-Content -Path (Join-Path $dataDir 'records.txt') -Value $recordLines -Encoding utf8

# 8) validation
function DataRowCount([string]$path) {
    $rows = Get-Content -Path $path
    if ($rows.Count -le 1) { return 0 }
    return $rows.Count - 1
}

$coreCounts = [ordered]@{
    'outpatients' = DataRowCount (Join-Path $dataDir 'outpatients.txt')
    'inpatients'  = DataRowCount (Join-Path $dataDir 'inpatients.txt')
    'doctors'     = DataRowCount (Join-Path $dataDir 'doctors.txt')
    'records'     = DataRowCount (Join-Path $dataDir 'records.txt')
    'medicines'   = DataRowCount (Join-Path $dataDir 'medicines.txt')
    'beds'        = DataRowCount (Join-Path $dataDir 'beds.txt')
    'departments' = DataRowCount (Join-Path $dataDir 'departments.txt')
}

$doctorByDept = @{}
foreach ($d in $depts) { $doctorByDept[$d.id] = 0 }
foreach ($line in (Get-Content (Join-Path $dataDir 'doctors.txt') | Select-Object -Skip 1)) {
    $f = $line -split "`t"
    if ($f.Count -ge 3) { $doctorByDept[$f[2]]++ }
}

$bedStats = @{}
foreach ($d in $depts) { $bedStats[$d.id] = [ordered]@{ total = 0; occupied = 0 } }
foreach ($line in (Get-Content (Join-Path $dataDir 'beds.txt') | Select-Object -Skip 1)) {
    $f = $line -split "`t"
    if ($f.Count -ge 4) {
        $deptId = $f[1]
        $occ = [int]$f[2]
        $bedStats[$deptId].total++
        if ($occ -eq 1) { $bedStats[$deptId].occupied++ }
    }
}

$totals = @($bedStats.Values | ForEach-Object { [int]$_.total })
$occupieds = @($bedStats.Values | ForEach-Object { [int]$_.occupied })
$maxTotal = ($totals | Measure-Object -Maximum).Maximum
$minTotal = ($totals | Measure-Object -Minimum).Minimum
$maxOcc = ($occupieds | Measure-Object -Maximum).Maximum
$minOcc = ($occupieds | Measure-Object -Minimum).Minimum

$errors = @()
foreach ($k in @('outpatients','inpatients','doctors','records','medicines','beds')) {
    if ($coreCounts[$k] -lt 30) { $errors += "core file $k < 30: $($coreCounts[$k])" }
}
if ($coreCounts['outpatients'] -lt 100) { $errors += 'outpatients < 100' }
if ($coreCounts['inpatients'] -lt 30) { $errors += 'inpatients < 30' }
if ($coreCounts['doctors'] -lt 20) { $errors += 'doctors < 20' }
if ($coreCounts['departments'] -lt 5) { $errors += 'departments < 5' }
if ($coreCounts['medicines'] -lt 20) { $errors += 'medicines < 20' }

foreach ($d in $depts) {
    if ($doctorByDept[$d.id] -lt 3) { $errors += "dept $($d.id) doctors < 3" }
    $t = [int]$bedStats[$d.id].total
    $o = [int]$bedStats[$d.id].occupied
    if ($o -lt 1) { $errors += "dept $($d.id) has no inpatients" }
    if ($o -gt ($t - 2)) { $errors += "dept $($d.id) does not keep 2 empty beds" }
}

if (($maxTotal - $minTotal) -gt 1) { $errors += "total beds not balanced: max=$maxTotal min=$minTotal" }
if (($maxOcc - $minOcc) -gt 1) { $errors += "occupied beds not balanced: max=$maxOcc min=$minOcc" }

if ($errors.Count -gt 0) {
    Write-Host '=== VALIDATION FAILED ===' -ForegroundColor Red
    $errors | ForEach-Object { Write-Host $_ -ForegroundColor Red }
    throw 'Data generation validation failed.'
}

Write-Host '=== DATA GENERATION OK ===' -ForegroundColor Green
Write-Host ("counts: outpatients={0}, inpatients={1}, doctors={2}, beds={3}, medicines={4}, records={5}, departments={6}" -f `
    $coreCounts['outpatients'], $coreCounts['inpatients'], $coreCounts['doctors'], $coreCounts['beds'], $coreCounts['medicines'], $coreCounts['records'], $coreCounts['departments'])
Write-Host ("balance: total_beds max-min={0}, occupied max-min={1}" -f ($maxTotal - $minTotal), ($maxOcc - $minOcc))
foreach ($d in $depts) {
    Write-Host ("{0}: total={1}, occupied={2}, empty={3}, doctors={4}" -f $d.id, $bedStats[$d.id].total, $bedStats[$d.id].occupied, ($bedStats[$d.id].total - $bedStats[$d.id].occupied), $doctorByDept[$d.id])
}
