@{
    # Warnings count as failures in CI.
    Severity            = @('Error', 'Warning')
    IncludeDefaultRules = $true

    ExcludeRules        = @(
        # The installer prints short coloured progress lines on purpose.
        'PSAvoidUsingWriteHost'
    )

    Rules               = @{
        PSUseCompatibleSyntax = @{
            Enable         = $true
            TargetVersions = @('5.1', '7.4')
        }
    }
}
