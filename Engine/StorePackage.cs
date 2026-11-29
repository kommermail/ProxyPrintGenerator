// StorePackage.cs
// Tells the app whether it was installed from the Microsoft Store (an
// MSIX package) or unzipped from a GitHub release. The Store copy is
// updated by the Store, so the GitHub updater stays out of the way, and
// it doesn't download printer driver installers by itself (Store policy).
// The same exe serves both: only how it was installed differs.

using System.Runtime.InteropServices;

namespace ProxyPrintGenerator.Engine;

public static class StorePackage
{
    private const int AppModelErrorNoPackage = 15700;

    /// True when running from an installed MSIX package (the Store build).
    public static bool IsPackaged { get; } = Detect();

    private static bool Detect()
    {
        try
        {
            uint length = 0;
            return GetCurrentPackageFullName(ref length, null) != AppModelErrorNoPackage;
        }
        catch { return false; } // very old Windows without the API: never packaged
    }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int GetCurrentPackageFullName(ref uint packageFullNameLength, char[]? packageFullName);
}
