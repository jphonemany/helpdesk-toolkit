function ConvertTo-HdSafeCsvValue {
    <#
    .SYNOPSIS
    Stops a text value from running as a formula when a CSV is opened in Excel.

    .DESCRIPTION
    Excel (and Google Sheets, LibreOffice) treat a cell that starts with = + - @ (or a tab or
    carriage return) as a formula, even inside quotes. Names in a new-hire CSV and software
    names in the registry are typed by other people, so a value like =HYPERLINK("http://...")
    could turn the audit log into a phishing link or worse. Putting a single quote in front
    makes the spreadsheet show it as plain text. Only text is changed: other values (dates,
    numbers, $null) and text that doesn't start with those characters are returned as-is.
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)][AllowNull()][AllowEmptyString()]$Value
    )
    process {
        if ($Value -is [string] -and $Value.Length -gt 0 -and
            @('=', '+', '-', '@', "`t", "`r") -contains [string]$Value[0]) {
            return "'" + $Value
        }
        return $Value
    }
}

function ConvertTo-HdSafeCsvRow {
    <#
    .SYNOPSIS
    Returns a copy of an object with every property made safe for CSV export.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]$InputObject
    )
    process {
        $row = [ordered]@{}
        foreach ($property in $InputObject.PSObject.Properties) {
            $row[$property.Name] = ConvertTo-HdSafeCsvValue -Value $property.Value
        }
        [pscustomobject]$row
    }
}
