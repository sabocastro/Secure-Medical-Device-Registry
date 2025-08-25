# 🏥 Secure Medical Device Registry (MedDevice)

A decentralized blockchain-based registry for medical devices built on the Stacks blockchain using Clarity smart contracts. This system provides secure, transparent, and immutable tracking of medical device ownership, maintenance history, and recall management.

## ✨ Features

- 📋 **Device Registration**: Register medical devices with complete metadata
- 🔄 **Ownership Transfer**: Secure transfer of device ownership between parties
- 🔧 **Maintenance Tracking**: Comprehensive maintenance history and scheduling
- ⚠️ **Recall Management**: Automated recall notifications and tracking
- 👥 **Multi-party Access**: Support for manufacturers, owners, and regulatory authorities
- 🔍 **Transparent Auditing**: Immutable record of all device activities

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js (for running tests)

### Installation

1. Clone the repository:
```bash
git clone https://github.com/your-repo/Secure-Medical-Device-Registry
cd Secure-Medical-Device-Registry
```

2. Install dependencies:
```bash
npm install
```

3. Run tests:
```bash
clarinet test
```

## 📖 Usage

### 1. Register a New Device 🆕

Register a medical device with the registry:

```clarity
(contract-call? .MedDevice register-device 
  "SN123456789" 
  "MedTech Corp" 
  "CardioMonitor Pro" 
  "cardiac-monitor" 
  u1640995200)
```

Parameters:
- `serial-number`: Unique device serial number (max 64 chars)
- `manufacturer`: Manufacturer name (max 128 chars) 
- `model`: Device model (max 128 chars)
- `device-type`: Type of device (max 64 chars)
- `manufacture-date`: Unix timestamp of manufacture date

### 2. Transfer Device Ownership 📤

Initiate a device transfer:

```clarity
(contract-call? .MedDevice transfer-device 
  u1 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
  "Sale to hospital")
```

Then the new owner must approve:

```clarity
(contract-call? .MedDevice approve-transfer u1 u12345)
```

### 3. Add Maintenance Records 🔧

Track device maintenance:

```clarity
(contract-call? .MedDevice add-maintenance-record 
  u1 
  "routine-calibration" 
  "Annual calibration performed according to spec XYZ" 
  u1641000000 
  (some u1672536000) 
  (some u50000))
```

### 4. Issue Device Recalls ⚠️

Regulatory authorities can issue recalls:

```clarity
(contract-call? .MedDevice issue-recall 
  u1 
  "high" 
  (list "LOT001" "LOT002") 
  "Potential battery defect may cause device malfunction")
```

### 5. Update Device Status 📊

Device owners can update status:

```clarity
(contract-call? .MedDevice update-device-status u1 "maintenance")
```

## 🔍 Query Functions

### Get Device Information

```clarity
(contract-call? .MedDevice get-device u1)
```

### Check User's Devices

```clarity
(contract-call? .MedDevice get-user-devices 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Get Maintenance Records

```clarity
(contract-call? .MedDevice get-maintenance-record u1)
```

### Check Recall Status

```clarity
(contract-call? .MedDevice is-device-recalled u1)
(contract-call? .MedDevice get-recall-info u1)
```

### Get Manufacturer Devices

```clarity
(contract-call? .MedDevice get-manufacturer-devices "MedTech Corp")
```

## 📊 Data Structure

### Device Record
- Device ID (unique identifier)
- Serial number
- Manufacturer
- Model and type
- Current owner
- Status (active, maintenance, recalled, etc.)
- Manufacture date
- Registration block height
- Recall information

### Maintenance Record
- Maintenance ID
- Associated device ID
- Maintenance type and description
- Technician who performed work
- Date performed
- Next maintenance due date
- Cost (optional)

### Transfer Record
- Device ID and transfer block
- From/to owners
- Transfer reason
- Approval status

## 🛡️ Security Features

- **Access Control**: Only device owners can transfer or update their devices
- **Recall Authority**: Only contract owner can issue recalls
- **Immutable History**: All records are permanently stored on blockchain
- **Input Validation**: Comprehensive validation of all inputs
- **Transfer Approval**: Two-step transfer process for security

## 🏗️ Contract Architecture

The contract uses several data structures:
- `devices`: Main device registry
- `device-maintenance`: Maintenance history
- `device-transfers`: Transfer records
- `user-devices`: User's device lists
- `device-recalls`: Recall information
- `manufacturer-devices`: Manufacturer device tracking

## 🧪 Testing

Run the test suite:

```bash
clarinet test
```

Check contract syntax:

```bash
clarinet check
```

## 📄 License

MIT License - see LICENSE file for details.

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit your changes (`git commit -m '🎉 Add some AmazingFeature'`)
4. Push to the branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

## 📞 Support

For support, please open an issue on GitHub or contact the development team.

---

Made with ❤️ for healthcare transparency and security
