<#
.SYNOPSIS
    ZIP & Amiga/Unix .Z Archive Engine for Windows PowerShell 5.1 (.NET 4.5+).
    Supports Password-Protected ZIPs and Amiga/Unix .Z (LZW) files with zero external DLLs.
    Accepts file paths (-Path) OR raw byte arrays (-Bytes $zipBytes).
#>

if (-not ([System.Management.Automation.PSTypeName]'PowerShellZip.UnixCompressZ').Type) {
    $csharpCode = @'
using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;

namespace PowerShellZip
{
    public class ZipArchiveEntry
    {
        private readonly ZipArchiveSession session;
        internal AesExtraInfo AesInfo { get; set; }

        public string Name { get; set; }
        public long CompressedSize { get; set; }
        public long UncompressedSize { get; set; }
        public uint Crc32 { get; set; }
        public bool IsEncrypted { get; set; }
        public string EncryptionType { get; set; }
        public bool IsDirectory { get; set; }
        public DateTime LastModified { get; set; }
        public ushort CompressionMethod { get; set; }
        public long HeaderOffset { get; set; }

        private byte[] modifiedBytes = null;
        public bool IsModified { get { return modifiedBytes != null; } }

        public ZipArchiveEntry() { }

        internal ZipArchiveEntry(ZipArchiveSession ownerSession)
        {
            this.session = ownerSession;
        }

        public byte[] GetBytes()
        {
            if (modifiedBytes != null) return (byte[])modifiedBytes.Clone();
            if (IsDirectory) return new byte[0];
            if (session == null) throw new InvalidOperationException("No archive session bound to this entry.");
            return session.ExtractEntryBytes(this);
        }

        public string GetText(Encoding encoding = null)
        {
            byte[] bytes = GetBytes();
            Encoding enc = encoding ?? Encoding.UTF8;
            return enc.GetString(bytes);
        }

        public void SetBytes(byte[] newContent)
        {
            if (IsDirectory) throw new InvalidOperationException("Cannot set content on a directory entry.");
            this.modifiedBytes = (byte[])newContent.Clone();
            this.UncompressedSize = newContent.Length;
        }

        public void SetText(string text, Encoding encoding = null)
        {
            Encoding enc = encoding ?? Encoding.UTF8;
            SetBytes(enc.GetBytes(text));
        }

        public void SaveAs(string destinationFilePath, bool overwrite = true)
        {
            if (string.IsNullOrEmpty(destinationFilePath)) throw new ArgumentNullException("destinationFilePath");
            string fullPath = Path.GetFullPath(destinationFilePath);
            string dir = Path.GetDirectoryName(fullPath);
            if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir)) Directory.CreateDirectory(dir);

            if (IsDirectory)
            {
                if (!Directory.Exists(fullPath)) Directory.CreateDirectory(fullPath);
                return;
            }

            if (File.Exists(fullPath) && !overwrite) return;
            byte[] data = GetBytes();
            File.WriteAllBytes(fullPath, data);

            try
            {
                if (LastModified > DateTime.MinValue && LastModified < DateTime.MaxValue)
                    File.SetLastWriteTime(fullPath, LastModified);
            }
            catch { }
        }

        public override string ToString()
        {
            return string.Format("{0} ({1} bytes{2})", Name, UncompressedSize, IsEncrypted ? ", " + EncryptionType : "");
        }
    }

    public class ZipArchiveSession : IDisposable
    {
        private Stream archiveStream;
        private bool ownsStream = true;
        private bool isDisposed = false;

        public string ZipPath { get; private set; }
        public string Password { get; set; }
        public bool IsEncrypted { get; private set; }
        public string EncryptionType { get; private set; }
        public string Format { get; private set; } // "ZIP" or "UnixCompressZ"
        public List<ZipArchiveEntry> Entries { get; private set; }

        public int Count { get { return Entries != null ? Entries.Count : 0; } }

        public ZipArchiveSession(string zipPath, string password = null)
        {
            if (string.IsNullOrEmpty(zipPath)) throw new ArgumentNullException("zipPath");
            if (!File.Exists(zipPath)) throw new FileNotFoundException("Archive not found", zipPath);

            this.ZipPath = Path.GetFullPath(zipPath);
            this.Password = password;
            this.archiveStream = new FileStream(this.ZipPath, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
            this.ownsStream = true;
            ParseArchive();
        }

        public ZipArchiveSession(byte[] zipBytes, string password = null)
        {
            if (zipBytes == null) throw new ArgumentNullException("zipBytes");

            this.ZipPath = "<in-memory-bytes>";
            this.Password = password;
            this.archiveStream = new MemoryStream(zipBytes, false);
            this.ownsStream = true;
            ParseArchive();
        }

        public ZipArchiveSession(Stream stream, string password = null, bool leaveOpen = false)
        {
            if (stream == null) throw new ArgumentNullException("stream");
            if (!stream.CanSeek || !stream.CanRead) throw new ArgumentException("Stream must be seekable and readable.", "stream");

            this.ZipPath = "<stream>";
            this.Password = password;
            this.archiveStream = stream;
            this.ownsStream = !leaveOpen;
            ParseArchive();
        }

        private void ParseArchive()
        {
            // Check for Unix/Amiga Compress (.Z) magic header 0x1F 0x9D
            if (UnixCompressZ.IsCompressedZ(this.archiveStream))
            {
                this.Format = "UnixCompressZ";
                this.IsEncrypted = false;
                this.EncryptionType = "None";

                string innerName = "extracted_file";
                if (!string.IsNullOrEmpty(this.ZipPath) && !this.ZipPath.StartsWith("<"))
                {
                    string fname = Path.GetFileName(this.ZipPath);
                    if (fname.EndsWith(".Z", StringComparison.OrdinalIgnoreCase))
                        innerName = fname.Substring(0, fname.Length - 2);
                    else
                        innerName = fname + ".decompressed";
                }

                ZipArchiveEntry entry = new ZipArchiveEntry(this)
                {
                    Name = innerName,
                    CompressedSize = this.archiveStream.Length,
                    UncompressedSize = -1,
                    IsEncrypted = false,
                    EncryptionType = "None",
                    IsDirectory = false,
                    LastModified = (!string.IsNullOrEmpty(this.ZipPath) && File.Exists(this.ZipPath)) ? File.GetLastWriteTime(this.ZipPath) : DateTime.Now,
                    CompressionMethod = 9999, // LZW classic
                    HeaderOffset = 0
                };

                this.Entries = new List<ZipArchiveEntry> { entry };
                return;
            }

            // Standard ZIP parsing
            this.Format = "ZIP";
            this.Entries = ZipDecryptor.ReadCentralDirectoryInternal(this.archiveStream, this);
            int encCount = 0;
            string detectedType = "None";

            foreach (ZipArchiveEntry entry in this.Entries)
            {
                if (entry.IsEncrypted)
                {
                    encCount++;
                    if (detectedType == "None") detectedType = entry.EncryptionType;
                    else if (detectedType != entry.EncryptionType) detectedType = "Mixed";
                }
            }

            this.IsEncrypted = encCount > 0;
            this.EncryptionType = detectedType;
        }

        public bool TestPassword(string testPassword = null)
        {
            if (this.Format == "UnixCompressZ") return true;
            string pwd = testPassword != null ? testPassword : this.Password;
            if (!this.IsEncrypted) return true;
            if (string.IsNullOrEmpty(pwd)) return false;

            foreach (ZipArchiveEntry entry in this.Entries)
            {
                if (!entry.IsEncrypted || entry.IsDirectory) continue;
                if (!ZipDecryptor.VerifyEntryPasswordInternal(this.archiveStream, entry, pwd))
                    return false;
            }
            return true;
        }

        internal byte[] ExtractEntryBytes(ZipArchiveEntry entry)
        {
            if (isDisposed) throw new ObjectDisposedException("ZipArchiveSession");

            if (this.Format == "UnixCompressZ")
            {
                this.archiveStream.Seek(0, SeekOrigin.Begin);
                return UnixCompressZ.Decompress(this.archiveStream);
            }

            using (MemoryStream ms = new MemoryStream())
            {
                ZipDecryptor.ExtractSingleEntryToStream(this.archiveStream, entry, ms, this.Password);
                return ms.ToArray();
            }
        }

        public ZipArchiveEntry GetEntry(string entryName)
        {
            if (string.IsNullOrEmpty(entryName)) return null;
            foreach (ZipArchiveEntry e in Entries)
            {
                if (string.Equals(e.Name, entryName, StringComparison.OrdinalIgnoreCase) ||
                    string.Equals(e.Name.Replace('/', (char)92), entryName.Replace('/', (char)92), StringComparison.OrdinalIgnoreCase))
                {
                    return e;
                }
            }
            return null;
        }

        public List<string> Save(string destinationDirectory, bool overwrite = true, IEnumerable<ZipArchiveEntry> entriesToSave = null)
        {
            if (string.IsNullOrEmpty(destinationDirectory)) throw new ArgumentNullException("destinationDirectory");

            string targetRoot = Path.GetFullPath(destinationDirectory);
            if (!targetRoot.EndsWith(Path.DirectorySeparatorChar.ToString()))
                targetRoot += Path.DirectorySeparatorChar;

            if (!Directory.Exists(targetRoot)) Directory.CreateDirectory(targetRoot);

            IEnumerable<ZipArchiveEntry> targets = entriesToSave ?? this.Entries;
            List<string> extractedFiles = new List<string>();

            foreach (ZipArchiveEntry entry in targets)
            {
                string sanitizedName = entry.Name.Replace('/', Path.DirectorySeparatorChar).Replace((char)92, Path.DirectorySeparatorChar);
                string fullPath = Path.GetFullPath(Path.Combine(targetRoot, sanitizedName));

                if (!fullPath.StartsWith(targetRoot, StringComparison.OrdinalIgnoreCase))
                {
                    throw new System.Security.SecurityException(
                        string.Format("ZipSlip violation: entry '{0}' escapes destination.", entry.Name));
                }

                if (entry.IsDirectory)
                {
                    if (!Directory.Exists(fullPath)) Directory.CreateDirectory(fullPath);
                    continue;
                }

                string parentDir = Path.GetDirectoryName(fullPath);
                if (!Directory.Exists(parentDir)) Directory.CreateDirectory(parentDir);

                if (File.Exists(fullPath) && !overwrite) continue;

                if (this.Format == "UnixCompressZ" || entry.IsModified)
                {
                    byte[] data = entry.GetBytes();
                    File.WriteAllBytes(fullPath, data);
                }
                else
                {
                    using (FileStream outStream = new FileStream(fullPath, FileMode.Create, FileAccess.Write, FileShare.None))
                    {
                        ZipDecryptor.ExtractSingleEntryToStream(this.archiveStream, entry, outStream, this.Password);
                    }
                }

                try
                {
                    if (entry.LastModified > DateTime.MinValue && entry.LastModified < DateTime.MaxValue)
                        File.SetLastWriteTime(fullPath, entry.LastModified);
                }
                catch { }

                extractedFiles.Add(fullPath);
            }

            return extractedFiles;
        }

        public void Dispose()
        {
            if (!isDisposed)
            {
                if (archiveStream != null && ownsStream)
                {
                    archiveStream.Dispose();
                    archiveStream = null;
                }
                isDisposed = true;
            }
        }
    }

    public class ZipTestResult
    {
        public bool IsValid { get; set; }
        public bool IsEncrypted { get; set; }
        public int TotalEntries { get; set; }
        public int EncryptedEntries { get; set; }
        public string EncryptionType { get; set; }
        public string Format { get; set; }
        public string ErrorMessage { get; set; }
        public List<ZipArchiveEntry> Entries { get; set; }
        public ZipTestResult() { Entries = new List<ZipArchiveEntry>(); Format = "ZIP"; }
    }

    internal class AesExtraInfo
    {
        public ushort VendorVersion { get; set; }
        public byte Strength { get; set; }
        public ushort ActualCompressionMethod { get; set; }
        public int KeyLength { get { return Strength == 1 ? 16 : Strength == 2 ? 24 : 32; } }
        public int SaltLength { get { return Strength == 1 ? 8 : Strength == 2 ? 12 : 16; } }
    }

    /// <summary>
    /// Pure .NET implementation of Unix / Amiga .Z decompressor (classic LZW adaptive dictionary).
    /// Conforms strictly to GNU gzip unlzw.c and 7-Zip uncompress algorithms.
    /// Accurately implements n_bits boundary bit alignment and block-mode table clearing.
    /// Magic bytes: 0x1F, 0x9D (31, 157). Zero external dependencies.
    /// </summary>
    public static class UnixCompressZ
    {
        public const byte MAGIC_1 = 0x1F;
        public const byte MAGIC_2 = 0x9D;

        public static bool IsCompressedZ(Stream stream)
        {
            if (stream == null || stream.Length < 3) return false;
            long originalPos = stream.Position;
            try
            {
                stream.Seek(0, SeekOrigin.Begin);
                int b1 = stream.ReadByte();
                int b2 = stream.ReadByte();
                return (b1 == MAGIC_1 && b2 == MAGIC_2);
            }
            finally
            {
                stream.Seek(originalPos, SeekOrigin.Begin);
            }
        }

        public static bool IsCompressedZ(byte[] bytes)
        {
            if (bytes == null || bytes.Length < 3) return false;
            return (bytes[0] == MAGIC_1 && bytes[1] == MAGIC_2);
        }

        public static byte[] Decompress(byte[] compressedBytes)
        {
            using (MemoryStream inMs = new MemoryStream(compressedBytes, false))
            using (MemoryStream outMs = new MemoryStream())
            {
                Decompress(inMs, outMs);
                return outMs.ToArray();
            }
        }

        public static byte[] Decompress(Stream inStream)
        {
            using (MemoryStream outMs = new MemoryStream())
            {
                Decompress(inStream, outMs);
                return outMs.ToArray();
            }
        }

        public static void Decompress(Stream inStream, Stream outStream)
        {
            int magic1 = inStream.ReadByte();
            int magic2 = inStream.ReadByte();
            if (magic1 != MAGIC_1 || magic2 != MAGIC_2)
            {
                throw new InvalidDataException("Not a valid Unix/Amiga .Z compressed stream (magic mismatch 0x1F 0x9D).");
            }

            int headerByte = inStream.ReadByte();
            if (headerByte < 0) throw new EndOfStreamException("Truncated .Z header.");

            bool blockMode = (headerByte & 0x80) != 0;
            int maxBits = headerByte & 0x1F;
            if (maxBits < 9 || maxBits > 16)
            {
                throw new InvalidDataException(string.Format("Invalid .Z maxBits: {0} (must be between 9 and 16).", maxBits));
            }

            const int INIT_BITS = 9;
            const int FIRST = 257;
            const int CLEAR = 256;
            int maxMaxCode = 1 << maxBits;

            int nBits = INIT_BITS;
            int maxCode = (1 << nBits) - 1;
            int freeEnt = blockMode ? FIRST : 256;
            int bitmask = (1 << nBits) - 1;

            int[] tabPrefix = new int[maxMaxCode];
            byte[] tabSuffix = new byte[maxMaxCode];
            byte[] stack = new byte[maxMaxCode + 1024];

            for (int i = 0; i < 256; i++)
            {
                tabPrefix[i] = -1;
                tabSuffix[i] = (byte)i;
            }

            // Read the compressed payload into memory for precise random bit-access
            byte[] inbuf;
            if (inStream is MemoryStream)
            {
                MemoryStream ms = (MemoryStream)inStream;
                long cur = ms.Position;
                long len = ms.Length - cur;
                inbuf = new byte[len];
                ms.Read(inbuf, 0, (int)len);
            }
            else
            {
                using (MemoryStream ms = new MemoryStream())
                {
                    byte[] temp = new byte[65536];
                    int r;
                    while ((r = inStream.Read(temp, 0, temp.Length)) > 0)
                        ms.Write(temp, 0, r);
                    inbuf = ms.ToArray();
                }
            }

            int insize = inbuf.Length;
            long inbits = (long)insize << 3;
            int inbufOffset = 0;
            int posbits = 0;

            int oldcode = -1;
            byte finchar = 0;

            while (true)
            {
                // When freeEnt exceeds maxCode, compress flushes posbits to the next (nBits * 8) bit boundary,
                // resets posbits = 0, and increments nBits!
                if (freeEnt > maxCode)
                {
                    int step = nBits << 3;
                    int rem = (posbits - 1 + step) % step;
                    posbits = (posbits - 1) + (step - rem);

                    inbufOffset += (posbits >> 3);
                    posbits = 0;

                    nBits++;
                    if (nBits == maxBits)
                        maxCode = maxMaxCode;
                    else
                        maxCode = (1 << nBits) - 1;

                    bitmask = (1 << nBits) - 1;
                }

                long currentBit = ((long)inbufOffset << 3) + posbits;
                if (currentBit + nBits > inbits)
                    break;

                // Read nBits at inbufOffset + (posbits >> 3)
                int byteOffset = inbufOffset + (posbits >> 3);
                int bitShift = posbits & 7;

                int code = inbuf[byteOffset];
                if (byteOffset + 1 < insize)
                    code |= (inbuf[byteOffset + 1] << 8);
                if (byteOffset + 2 < insize)
                    code |= (inbuf[byteOffset + 2] << 16);

                code = (code >> bitShift) & bitmask;
                posbits += nBits;

                // First code handling
                if (oldcode == -1)
                {
                    if (code >= 256)
                        throw new InvalidDataException(string.Format("Corrupt .Z stream: initial code {0} must be literal.", code));

                    oldcode = code;
                    finchar = (byte)code;
                    outStream.WriteByte(finchar);
                    continue;
                }

                // Block mode CLEAR handling
                if (code == CLEAR && blockMode)
                {
                    for (int i = 0; i < 256; i++) tabPrefix[i] = -1;
                    freeEnt = FIRST - 1; // 256

                    int step = nBits << 3;
                    int rem = (posbits - 1 + step) % step;
                    posbits = (posbits - 1) + (step - rem);

                    inbufOffset += (posbits >> 3);
                    posbits = 0;

                    nBits = INIT_BITS;
                    maxCode = (nBits == maxBits) ? maxMaxCode : (1 << nBits) - 1;
                    bitmask = (1 << nBits) - 1;

                    continue;
                }

                int incode = code;
                int stackPtr = 0;

                // Special case for KwKwK string
                if (code >= freeEnt)
                {
                    if (code > freeEnt)
                    {
                        throw new InvalidDataException(string.Format("Corrupt .Z stream: code {0} exceeds freeEnt {1}.", code, freeEnt));
                    }
                    stack[stackPtr++] = finchar;
                    code = oldcode;
                }

                // Traverse dictionary prefix chain
                while (code >= 256)
                {
                    stack[stackPtr++] = tabSuffix[code];
                    code = tabPrefix[code];
                    if (code < 0 || code >= maxMaxCode)
                    {
                        throw new InvalidDataException("Corrupt .Z dictionary pointer chain.");
                    }
                }

                finchar = tabSuffix[code];
                stack[stackPtr++] = finchar;

                // Output decoded bytes in forward order
                for (int i = stackPtr - 1; i >= 0; i--)
                {
                    outStream.WriteByte(stack[i]);
                }

                // Add new entry to dictionary
                if (freeEnt < maxMaxCode)
                {
                    tabPrefix[freeEnt] = oldcode;
                    tabSuffix[freeEnt] = finchar;
                    freeEnt++;
                }

                oldcode = incode;
            }
        }
    }

    public static class ZipDecryptor
    {
        public static ZipArchiveSession Open(string zipPath, string password = null)
        {
            return new ZipArchiveSession(zipPath, password);
        }

        public static ZipArchiveSession Open(byte[] zipBytes, string password = null)
        {
            return new ZipArchiveSession(zipBytes, password);
        }

        public static ZipArchiveSession Open(Stream stream, string password = null)
        {
            return new ZipArchiveSession(stream, password);
        }

        public static bool TestPassword(string zipPath, string password) { try { return TestArchive(zipPath, password).IsValid; } catch { return false; } }
        public static bool TestPassword(byte[] zipBytes, string password) { try { return TestArchive(zipBytes, password).IsValid; } catch { return false; } }

        public static ZipTestResult TestArchive(string zipPath, string password)
        {
            if (string.IsNullOrEmpty(zipPath) || !File.Exists(zipPath))
            {
                ZipTestResult err = new ZipTestResult { IsValid = false, ErrorMessage = string.Format("File not found: {0}", zipPath) };
                return err;
            }
            try { using (ZipArchiveSession session = new ZipArchiveSession(zipPath, password)) return EvaluateSession(session, password); }
            catch (Exception ex) { return new ZipTestResult { IsValid = false, ErrorMessage = ex.Message }; }
        }

        public static ZipTestResult TestArchive(byte[] zipBytes, string password)
        {
            if (zipBytes == null || zipBytes.Length == 0)
                return new ZipTestResult { IsValid = false, ErrorMessage = "Byte array is null or empty." };
            try { using (ZipArchiveSession session = new ZipArchiveSession(zipBytes, password)) return EvaluateSession(session, password); }
            catch (Exception ex) { return new ZipTestResult { IsValid = false, ErrorMessage = ex.Message }; }
        }

        private static ZipTestResult EvaluateSession(ZipArchiveSession session, string password)
        {
            ZipTestResult result = new ZipTestResult
            {
                Format = session.Format,
                Entries = session.Entries,
                TotalEntries = session.Entries.Count,
                IsEncrypted = session.IsEncrypted,
                EncryptionType = session.EncryptionType
            };

            if (session.Format == "UnixCompressZ") { result.IsValid = true; return result; }

            int encCount = 0;
            foreach (ZipArchiveEntry e in session.Entries) if (e.IsEncrypted) encCount++;
            result.EncryptedEntries = encCount;

            if (!session.IsEncrypted) { result.IsValid = true; return result; }
            if (string.IsNullOrEmpty(password))
            {
                result.IsValid = false;
                result.ErrorMessage = "Archive contains encrypted entries, but no password was provided.";
                return result;
            }

            if (!session.TestPassword(password))
            {
                result.IsValid = false;
                result.ErrorMessage = "Password verification failed.";
                return result;
            }

            result.IsValid = true;
            return result;
        }

        public static List<string> Extract(string zipPath, string destinationDirectory, string password = null, bool overwrite = true)
        {
            using (ZipArchiveSession session = new ZipArchiveSession(zipPath, password))
                return session.Save(destinationDirectory, overwrite);
        }

        public static List<string> Extract(byte[] zipBytes, string destinationDirectory, string password = null, bool overwrite = true)
        {
            using (ZipArchiveSession session = new ZipArchiveSession(zipBytes, password))
                return session.Save(destinationDirectory, overwrite);
        }

        public static string DecompressZFile(string zFilePath, string destinationFilePath = null, bool overwrite = true)
        {
            if (string.IsNullOrEmpty(zFilePath)) throw new ArgumentNullException("zFilePath");
            if (!File.Exists(zFilePath)) throw new FileNotFoundException("File not found", zFilePath);

            string targetFile = destinationFilePath;
            if (string.IsNullOrEmpty(targetFile))
            {
                if (zFilePath.EndsWith(".Z", StringComparison.OrdinalIgnoreCase))
                    targetFile = zFilePath.Substring(0, zFilePath.Length - 2);
                else
                    targetFile = zFilePath + ".out";
            }

            using (FileStream inFs = new FileStream(zFilePath, FileMode.Open, FileAccess.Read, FileShare.Read))
            using (FileStream outFs = new FileStream(targetFile, overwrite ? FileMode.Create : FileMode.CreateNew, FileAccess.Write, FileShare.None))
            {
                UnixCompressZ.Decompress(inFs, outFs);
            }

            return targetFile;
        }

        public static byte[] DecompressZBytes(byte[] zBytes)
        {
            return UnixCompressZ.Decompress(zBytes);
        }

        internal static void ExtractSingleEntryToStream(Stream fs, ZipArchiveEntry entry, Stream outStream, string password)
        {
            fs.Seek(entry.HeaderOffset, SeekOrigin.Begin);
            BinaryReader reader = new BinaryReader(fs);

            uint sig = reader.ReadUInt32();
            if (sig != 0x04034b50) throw new InvalidDataException(string.Format("Invalid local header signature (0x{0:X8}) for: {1}", sig, entry.Name));

            ushort ver = reader.ReadUInt16();
            ushort flags = reader.ReadUInt16();
            ushort method = reader.ReadUInt16();
            ushort lastModTime = reader.ReadUInt16();
            ushort lastModDate = reader.ReadUInt16();
            uint localCrc = reader.ReadUInt32();
            uint localCompSize = reader.ReadUInt32();
            uint localUncompSize = reader.ReadUInt32();
            ushort nameLen = reader.ReadUInt16();
            ushort extraLen = reader.ReadUInt16();

            fs.Seek(entry.HeaderOffset + 30 + nameLen + extraLen, SeekOrigin.Begin);

            bool isEncrypted = (flags & 1) != 0 || entry.IsEncrypted;
            if (isEncrypted && string.IsNullOrEmpty(password))
                throw new InvalidOperationException(string.Format("Entry '{0}' is password protected.", entry.Name));

            if (entry.CompressedSize <= 0 && localCompSize > 0) entry.CompressedSize = localCompSize;
            if (entry.UncompressedSize <= 0 && localUncompSize > 0) entry.UncompressedSize = localUncompSize;
            if (entry.Crc32 == 0 && localCrc > 0) entry.Crc32 = localCrc;

            if (entry.EncryptionType.IndexOf("AES", StringComparison.OrdinalIgnoreCase) >= 0)
                ExtractAesEntry(fs, entry, outStream, password);
            else if (isEncrypted)
                ExtractZipCryptoEntry(fs, entry, outStream, password, flags, lastModTime);
            else
                ExtractPlainEntry(fs, entry, outStream);
        }

        private static void ExtractPlainEntry(Stream fs, ZipArchiveEntry entry, Stream outStream)
        {
            if (entry.CompressionMethod == 0)
            {
                CopyStreamLimited(fs, outStream, entry.UncompressedSize);
            }
            else if (entry.CompressionMethod == 8)
            {
                using (SubStream limitedStream = new SubStream(fs, entry.CompressedSize))
                using (DeflateStream deflater = new DeflateStream(limitedStream, CompressionMode.Decompress, true))
                {
                    deflater.CopyTo(outStream);
                }
            }
            else throw new NotSupportedException(string.Format("Unsupported compression method: {0}", entry.CompressionMethod));
        }

        private static void ExtractZipCryptoEntry(Stream fs, ZipArchiveEntry entry, Stream outStream, string password, ushort flags, ushort lastModTime)
        {
            ZipCrypto crypto = new ZipCrypto();
            crypto.Init(password, flags);

            byte[] encHeader = new byte[12];
            int read = fs.Read(encHeader, 0, 12);
            if (read < 12) throw new InvalidDataException("Unexpected end of stream reading ZipCrypto header.");

            byte[] decHeader = new byte[12];
            for (int i = 0; i < 12; i++) decHeader[i] = crypto.DecryptByte(encHeader[i]);

            byte checkByte1 = (byte)(entry.Crc32 >> 24);
            byte checkByte2 = (byte)(lastModTime >> 8);
            if (decHeader[11] != checkByte1 && decHeader[11] != checkByte2)
                throw new InvalidDataException(string.Format("Incorrect password for '{0}'.", entry.Name));

            long payloadSize = entry.CompressedSize - 12;
            if (payloadSize < 0) throw new InvalidDataException(string.Format("Invalid compressed size for '{0}'.", entry.Name));

            if (entry.CompressionMethod == 0)
            {
                byte[] buffer = new byte[8192];
                long remaining = payloadSize;
                while (remaining > 0)
                {
                    int toRead = (int)Math.Min(buffer.Length, remaining);
                    int count = fs.Read(buffer, 0, toRead);
                    if (count <= 0) break;
                    for (int i = 0; i < count; i++) buffer[i] = crypto.DecryptByte(buffer[i]);
                    outStream.Write(buffer, 0, count);
                    remaining -= count;
                }
            }
            else if (entry.CompressionMethod == 8)
            {
                using (ZipCryptoDecryptStream decryptStream = new ZipCryptoDecryptStream(fs, crypto, payloadSize))
                using (DeflateStream deflater = new DeflateStream(decryptStream, CompressionMode.Decompress, true))
                {
                    deflater.CopyTo(outStream);
                }
            }
        }

        private static void ExtractAesEntry(Stream fs, ZipArchiveEntry entry, Stream outStream, string password)
        {
            AesExtraInfo aesInfo = entry.AesInfo;
            if (aesInfo == null) throw new InvalidDataException("Missing AES extra field info.");

            int saltLen = aesInfo.SaltLength;
            byte[] salt = new byte[saltLen];
            if (fs.Read(salt, 0, saltLen) < saltLen) throw new InvalidDataException("Truncated AES salt.");

            byte[] storedPv = new byte[2];
            if (fs.Read(storedPv, 0, 2) < 2) throw new InvalidDataException("Truncated AES password verification code.");

            int keyLen = aesInfo.KeyLength;
            byte[] pwdBytes = Encoding.UTF8.GetBytes(password);

            using (Rfc2898DeriveBytes pbkdf2 = new Rfc2898DeriveBytes(pwdBytes, salt, 1000))
            {
                byte[] aesKey = pbkdf2.GetBytes(keyLen);
                byte[] macKey = pbkdf2.GetBytes(keyLen);
                byte[] derivedPv = pbkdf2.GetBytes(2);

                if (derivedPv[0] != storedPv[0] || derivedPv[1] != storedPv[1])
                    throw new InvalidDataException(string.Format("Incorrect password for AES encrypted entry '{0}'.", entry.Name));

                long encryptedDataLen = entry.CompressedSize - saltLen - 2 - 10;
                if (encryptedDataLen < 0) throw new InvalidDataException("Invalid AES payload length.");

                using (AesCtrStream ctrStream = new AesCtrStream(fs, aesKey, encryptedDataLen))
                {
                    if (aesInfo.ActualCompressionMethod == 0)
                    {
                        ctrStream.CopyTo(outStream);
                    }
                    else if (aesInfo.ActualCompressionMethod == 8)
                    {
                        using (DeflateStream deflater = new DeflateStream(ctrStream, CompressionMode.Decompress, true))
                        {
                            deflater.CopyTo(outStream);
                        }
                    }
                }

                fs.Seek(10, SeekOrigin.Current);
            }
        }

        internal static bool VerifyEntryPasswordInternal(Stream fs, ZipArchiveEntry entry, string password)
        {
            try
            {
                fs.Seek(entry.HeaderOffset, SeekOrigin.Begin);
                BinaryReader reader = new BinaryReader(fs);
                uint sig = reader.ReadUInt32();
                if (sig != 0x04034b50) return false;

                ushort ver = reader.ReadUInt16();
                ushort flags = reader.ReadUInt16();
                ushort method = reader.ReadUInt16();
                ushort lastModTime = reader.ReadUInt16();
                ushort lastModDate = reader.ReadUInt16();
                uint localCrc = reader.ReadUInt32();
                uint localCompSize = reader.ReadUInt32();
                uint localUncompSize = reader.ReadUInt32();
                ushort nameLen = reader.ReadUInt16();
                ushort extraLen = reader.ReadUInt16();

                fs.Seek(entry.HeaderOffset + 30 + nameLen + extraLen, SeekOrigin.Begin);

                if (entry.EncryptionType.IndexOf("AES", StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    AesExtraInfo aesInfo = entry.AesInfo;
                    if (aesInfo == null) return false;
                    byte[] salt = new byte[aesInfo.SaltLength];
                    if (fs.Read(salt, 0, salt.Length) < salt.Length) return false;
                    byte[] storedPv = new byte[2];
                    if (fs.Read(storedPv, 0, 2) < 2) return false;

                    byte[] pwdBytes = Encoding.UTF8.GetBytes(password);
                    using (Rfc2898DeriveBytes pbkdf2 = new Rfc2898DeriveBytes(pwdBytes, salt, 1000))
                    {
                        pbkdf2.GetBytes(aesInfo.KeyLength);
                        pbkdf2.GetBytes(aesInfo.KeyLength);
                        byte[] derivedPv = pbkdf2.GetBytes(2);
                        return derivedPv[0] == storedPv[0] && derivedPv[1] == storedPv[1];
                    }
                }
                else
                {
                    ZipCrypto crypto = new ZipCrypto();
                    crypto.Init(password, flags);
                    byte[] encHeader = new byte[12];
                    if (fs.Read(encHeader, 0, 12) < 12) return false;

                    byte[] decHeader = new byte[12];
                    for (int i = 0; i < 12; i++)
                        decHeader[i] = crypto.DecryptByte(encHeader[i]);

                    byte checkByte1 = (byte)(entry.Crc32 >> 24);
                    byte checkByte2 = (byte)(lastModTime >> 8);
                    return (decHeader[11] == checkByte1 || decHeader[11] == checkByte2);
                }
            }
            catch { return false; }
        }

        internal static List<ZipArchiveEntry> ReadCentralDirectoryInternal(Stream fs, ZipArchiveSession ownerSession)
        {
            long eocdOffset = FindEndOfCentralDirectory(fs);
            if (eocdOffset < 0) throw new InvalidDataException("End of Central Directory record not found.");

            fs.Seek(eocdOffset, SeekOrigin.Begin);
            BinaryReader reader = new BinaryReader(fs);

            uint sig = reader.ReadUInt32();
            ushort diskNumber = reader.ReadUInt16();
            ushort cdStartDisk = reader.ReadUInt16();
            ushort entriesOnDisk = reader.ReadUInt16();
            ushort totalEntries = reader.ReadUInt16();
            uint cdSize = reader.ReadUInt32();
            uint cdOffset = reader.ReadUInt32();
            ushort commentLen = reader.ReadUInt16();

            long realTotalEntries = totalEntries;
            long realCdOffset = cdOffset;
            long realCdSize = cdSize;

            if (totalEntries == 0xFFFF || cdOffset == 0xFFFFFFFF || cdSize == 0xFFFFFFFF)
            {
                long zip64Eocd = FindZip64EndOfCentralDirectory(fs, eocdOffset);
                if (zip64Eocd >= 0)
                {
                    fs.Seek(zip64Eocd + 4, SeekOrigin.Begin);
                    ulong sizeOfZip64Eocd = reader.ReadUInt64();
                    ushort verMade = reader.ReadUInt16();
                    ushort verNeeded = reader.ReadUInt16();
                    uint diskNum = reader.ReadUInt32();
                    uint diskStart = reader.ReadUInt32();
                    ulong totalEntriesDisk = reader.ReadUInt64();
                    ulong totalEntries64 = reader.ReadUInt64();
                    ulong cdSize64 = reader.ReadUInt64();
                    ulong cdOffset64 = reader.ReadUInt64();

                    realTotalEntries = (long)totalEntries64;
                    realCdOffset = (long)cdOffset64;
                    realCdSize = (long)cdSize64;
                }
            }

            long expectedCdOffset = eocdOffset - realCdSize;
            if (expectedCdOffset >= 0 && expectedCdOffset != realCdOffset)
            {
                fs.Seek(expectedCdOffset, SeekOrigin.Begin);
                if (fs.Position + 4 <= fs.Length && reader.ReadUInt32() == 0x02014b50)
                    realCdOffset = expectedCdOffset;
            }

            fs.Seek(realCdOffset, SeekOrigin.Begin);
            List<ZipArchiveEntry> entries = new List<ZipArchiveEntry>((int)Math.Min(realTotalEntries, 100000));

            for (long i = 0; i < realTotalEntries; i++)
            {
                if (fs.Position + 46 > fs.Length) break;
                uint cdSig = reader.ReadUInt32();
                if (cdSig != 0x02014b50) break;

                ushort versionMadeBy = reader.ReadUInt16();
                ushort versionNeeded = reader.ReadUInt16();
                ushort flags = reader.ReadUInt16();
                ushort method = reader.ReadUInt16();
                ushort modTime = reader.ReadUInt16();
                ushort modDate = reader.ReadUInt16();
                uint crc32 = reader.ReadUInt32();
                uint compSize = reader.ReadUInt32();
                uint uncompSize = reader.ReadUInt32();
                ushort nameLen = reader.ReadUInt16();
                ushort extraLen = reader.ReadUInt16();
                ushort commentLenEntry = reader.ReadUInt16();
                ushort diskStart = reader.ReadUInt16();
                ushort internalAttrs = reader.ReadUInt16();
                uint externalAttrs = reader.ReadUInt32();
                uint localHeaderOffset = reader.ReadUInt32();

                Encoding enc;
                try { enc = ((flags & (1 << 11)) != 0) ? Encoding.UTF8 : Encoding.GetEncoding(437); }
                catch { enc = Encoding.UTF8; }

                byte[] nameBytes = reader.ReadBytes(nameLen);
                string entryName = enc.GetString(nameBytes);
                byte[] extraBytes = (extraLen > 0) ? reader.ReadBytes(extraLen) : new byte[0];
                if (commentLenEntry > 0) reader.ReadBytes(commentLenEntry);

                bool isEncrypted = (flags & 1) != 0;
                string encType = "None";
                AesExtraInfo aesInfo = null;

                if (method == 99 || HasAesExtraField(extraBytes, out aesInfo))
                {
                    encType = (aesInfo != null && aesInfo.KeyLength == 32) ? "WinZip AES-256" :
                              (aesInfo != null && aesInfo.KeyLength == 16) ? "WinZip AES-128" : "WinZip AES";
                    isEncrypted = true;
                }
                else if (isEncrypted)
                {
                    encType = "ZipCrypto";
                }

                bool isDir = entryName.EndsWith("/") || (entryName.Length > 0 && (entryName[entryName.Length - 1] == '/' || entryName[entryName.Length - 1] == (char)92));

                DateTime modDateTime = DateTime.MinValue;
                try
                {
                    int year = ((modDate >> 9) & 0x7F) + 1980;
                    int month = (modDate >> 5) & 0x0F;
                    int day = modDate & 0x1F;
                    int hour = (modTime >> 11) & 0x1F;
                    int minute = (modTime >> 5) & 0x3F;
                    int second = (modTime & 0x1F) * 2;
                    if (year >= 1980 && month >= 1 && month <= 12 && day >= 1 && day <= 31)
                        modDateTime = new DateTime(year, month, day, Math.Min(hour, 23), Math.Min(minute, 59), Math.Min(second, 59));
                }
                catch { }

                entries.Add(new ZipArchiveEntry(ownerSession)
                {
                    Name = entryName,
                    CompressedSize = compSize,
                    UncompressedSize = uncompSize,
                    Crc32 = crc32,
                    IsEncrypted = isEncrypted,
                    EncryptionType = encType,
                    IsDirectory = isDir,
                    LastModified = modDateTime,
                    CompressionMethod = method,
                    HeaderOffset = localHeaderOffset,
                    AesInfo = aesInfo
                });
            }

            return entries;
        }

        private static long FindEndOfCentralDirectory(Stream fs)
        {
            long length = fs.Length;
            if (length < 22) return -1;

            int maxSearch = (int)Math.Min(length, 65557L);
            byte[] buffer = new byte[maxSearch];
            long readStart = length - maxSearch;
            fs.Seek(readStart, SeekOrigin.Begin);

            int totalRead = 0;
            while (totalRead < maxSearch)
            {
                int r = fs.Read(buffer, totalRead, maxSearch - totalRead);
                if (r <= 0) break;
                totalRead += r;
            }

            for (int i = totalRead - 22; i >= 0; i--)
            {
                if (buffer[i] == 0x50 && buffer[i + 1] == 0x4b && buffer[i + 2] == 0x05 && buffer[i + 3] == 0x06)
                    return readStart + i;
            }

            return -1;
        }

        private static long FindZip64EndOfCentralDirectory(Stream fs, long eocdOffset)
        {
            if (eocdOffset < 20) return -1;
            fs.Seek(eocdOffset - 20, SeekOrigin.Begin);
            BinaryReader reader = new BinaryReader(fs);
            uint sig = reader.ReadUInt32();
            if (sig != 0x07064b50) return -1;

            uint diskNum = reader.ReadUInt32();
            ulong zip64EocdOffset = reader.ReadUInt64();
            uint totalDisks = reader.ReadUInt32();

            if ((long)zip64EocdOffset < 0 || (long)zip64EocdOffset > fs.Length - 56) return -1;

            fs.Seek((long)zip64EocdOffset, SeekOrigin.Begin);
            uint zip64Sig = reader.ReadUInt32();
            if (zip64Sig != 0x06064b50) return -1;

            return (long)zip64EocdOffset;
        }

        private static bool HasAesExtraField(byte[] extra, out AesExtraInfo aesInfo)
        {
            aesInfo = null;
            if (extra == null || extra.Length < 4) return false;
            int idx = 0;
            while (idx + 4 <= extra.Length)
            {
                ushort tag = (ushort)(extra[idx] | (extra[idx + 1] << 8));
                ushort len = (ushort)(extra[idx + 2] | (extra[idx + 3] << 8));
                idx += 4;
                if (tag == 0x9901 && idx + len <= extra.Length && len >= 7)
                {
                    ushort vendorVersion = (ushort)(extra[idx] | (extra[idx + 1] << 8));
                    byte strength = extra[idx + 4];
                    ushort actualMethod = (ushort)(extra[idx + 5] | (extra[idx + 6] << 8));
                    aesInfo = new AesExtraInfo { VendorVersion = vendorVersion, Strength = strength, ActualCompressionMethod = actualMethod };
                    return true;
                }
                idx += len;
            }
            return false;
        }

        private static void CopyStreamLimited(Stream source, Stream target, long length)
        {
            byte[] buf = new byte[8192];
            long rem = length;
            while (rem > 0)
            {
                int toRead = (int)Math.Min(buf.Length, rem);
                int read = source.Read(buf, 0, toRead);
                if (read <= 0) break;
                target.Write(buf, 0, read);
                rem -= read;
            }
        }
    }

    internal class ZipCrypto
    {
        private static readonly uint[] CrcTable = new uint[256];
        private uint key0, key1, key2;

        static ZipCrypto()
        {
            for (uint i = 0; i < 256; i++)
            {
                uint c = i;
                for (int j = 0; j < 8; j++) c = ((c & 1) != 0) ? (0xEDB88320 ^ (c >> 1)) : (c >> 1);
                CrcTable[i] = c;
            }
        }

        public void Init(string password, ushort flags)
        {
            key0 = 0x12345678; key1 = 0x23456789; key2 = 0x34567890;
            byte[] pwdBytes = ((flags & (1 << 11)) != 0) 
                ? Encoding.UTF8.GetBytes(password) 
                : Encoding.Default.GetBytes(password);

            for (int i = 0; i < pwdBytes.Length; i++) UpdateKeys(pwdBytes[i]);
        }

        public void UpdateKeys(byte b)
        {
            key0 = CrcTable[(key0 ^ b) & 0xFF] ^ (key0 >> 8);
            key1 += (byte)key0;
            key1 = (key1 * 134775813) + 1;
            key2 = CrcTable[(key2 ^ (byte)(key1 >> 24)) & 0xFF] ^ (key2 >> 8);
        }

        public byte DecryptByte(byte cipher)
        {
            ushort temp = (ushort)(key2 | 2);
            byte k = (byte)((temp * (temp ^ 1)) >> 8);
            byte plain = (byte)(cipher ^ k);
            UpdateKeys(plain);
            return plain;
        }
    }

    internal class ZipCryptoDecryptStream : Stream
    {
        private readonly Stream baseStream;
        private readonly ZipCrypto crypto;
        private readonly long length;
        private long position;

        public ZipCryptoDecryptStream(Stream baseStream, ZipCrypto crypto, long length)
        {
            this.baseStream = baseStream;
            this.crypto = crypto;
            this.length = length;
        }

        public override bool CanRead { get { return true; } }
        public override bool CanSeek { get { return false; } }
        public override bool CanWrite { get { return false; } }
        public override long Length { get { return length; } }
        public override long Position { get { return position; } set { throw new NotSupportedException(); } }

        public override int Read(byte[] buffer, int offset, int count)
        {
            if (position >= length) return 0;
            int toRead = (int)Math.Min(count, length - position);
            int read = baseStream.Read(buffer, offset, toRead);
            if (read <= 0) return 0;

            for (int i = 0; i < read; i++) buffer[offset + i] = crypto.DecryptByte(buffer[offset + i]);
            position += read;
            return read;
        }

        public override void Flush() { }
        public override long Seek(long offset, SeekOrigin origin) { throw new NotSupportedException(); }
        public override void SetLength(long value) { throw new NotSupportedException(); }
        public override void Write(byte[] buffer, int offset, int count) { throw new NotSupportedException(); }
    }

    internal class AesCtrStream : Stream
    {
        private readonly Stream baseStream;
        private readonly ICryptoTransform aesEncryptor;
        private readonly long length;
        private long position;
        private readonly byte[] counterBlock = new byte[16];
        private readonly byte[] keyStream = new byte[16];
        private int keyStreamIndex = 16;
        private ulong counter = 1;

        public AesCtrStream(Stream baseStream, byte[] aesKey, long length)
        {
            this.baseStream = baseStream;
            this.length = length;
            RijndaelManaged rijndael = new RijndaelManaged { KeySize = aesKey.Length * 8, Mode = CipherMode.ECB, Padding = PaddingMode.None, Key = aesKey };
            this.aesEncryptor = rijndael.CreateEncryptor();
        }

        public override bool CanRead { get { return true; } }
        public override bool CanSeek { get { return false; } }
        public override bool CanWrite { get { return false; } }
        public override long Length { get { return length; } }
        public override long Position { get { return position; } set { throw new NotSupportedException(); } }

        public override int Read(byte[] buffer, int offset, int count)
        {
            if (position >= length) return 0;
            int toRead = (int)Math.Min(count, length - position);
            int read = baseStream.Read(buffer, offset, toRead);
            if (read <= 0) return 0;

            for (int i = 0; i < read; i++)
            {
                if (keyStreamIndex >= 16)
                {
                    Array.Clear(counterBlock, 0, 16);
                    byte[] cBytes = BitConverter.GetBytes(counter);
                    Array.Copy(cBytes, counterBlock, cBytes.Length);
                    counter++;
                    aesEncryptor.TransformBlock(counterBlock, 0, 16, keyStream, 0);
                    keyStreamIndex = 0;
                }
                buffer[offset + i] = (byte)(buffer[offset + i] ^ keyStream[keyStreamIndex++]);
            }
            position += read;
            return read;
        }

        public override void Flush() { }
        public override long Seek(long offset, SeekOrigin origin) { throw new NotSupportedException(); }
        public override void SetLength(long value) { throw new NotSupportedException(); }
        public override void Write(byte[] buffer, int offset, int count) { throw new NotSupportedException(); }

        protected override void Dispose(bool disposing)
        {
            if (disposing && aesEncryptor != null) aesEncryptor.Dispose();
            base.Dispose(disposing);
        }
    }

    internal class SubStream : Stream
    {
        private readonly Stream baseStream;
        private readonly long length;
        private long position;

        public SubStream(Stream baseStream, long length)
        {
            this.baseStream = baseStream;
            this.length = length;
        }

        public override bool CanRead { get { return true; } }
        public override bool CanSeek { get { return false; } }
        public override bool CanWrite { get { return false; } }
        public override long Length { get { return length; } }
        public override long Position { get { return position; } set { throw new NotSupportedException(); } }

        public override int Read(byte[] buffer, int offset, int count)
        {
            if (position >= length) return 0;
            int toRead = (int)Math.Min(count, length - position);
            int read = baseStream.Read(buffer, offset, toRead);
            if (read > 0) position += read;
            return read;
        }

        public override void Flush() { }
        public override long Seek(long offset, SeekOrigin origin) { throw new NotSupportedException(); }
        public override void SetLength(long value) { throw new NotSupportedException(); }
        public override void Write(byte[] buffer, int offset, int count) { throw new NotSupportedException(); }
    }
}
'@

    Add-Type -TypeDefinition $csharpCode -ReferencedAssemblies "System.IO.Compression", "System.Security" -Language CSharp
}