# GrowFi - Agricultural Yield Farming Protocol

A decentralized farming protocol for growing digital crops on the Stacks blockchain. Plant seeds, tend your digital crops, and harvest yields in a gamified DeFi experience.

## 🌾 Overview

GrowFi transforms traditional yield farming into an engaging agricultural simulation where users can:
- Plant seeds (stake STX) in different crop fields
- Watch their crops grow over time based on growth rates
- Harvest yields and withdraw their original stakes
- Participate in a sustainable farming ecosystem

## 🚀 Key Features

### For Farmers (Users)
- **Plant Seeds**: Stake STX tokens as "seeds" in available crop fields
- **Multiple Crops**: Choose from different crop types with varying growth rates and requirements
- **Time-Based Growth**: Crops grow over time using block height as seasons
- **Harvest Yields**: Collect grown crops as STX rewards
- **Flexible Withdrawal**: Uproot seeds to withdraw original stake after harvest time

### For Farm Owner (Admin)
- **Create Fields**: Set up new crop fields with custom parameters
- **Manage Growth**: Adjust growth rates and field fertility
- **Add Fertilizer**: Provide rewards pool for farmer harvests
- **Emergency Controls**: Farm status management and emergency functions

## 📋 Contract Functions

### Read-Only Functions

#### `(get-farm-owner)`
Returns the current farm owner's principal.

#### `(is-farm-closed)`
Returns whether the farm is currently closed to new operations.

#### `(get-field-info field-id)`
Get detailed information about a specific crop field:
- `crop-name`: Name of the crop (max 32 characters)
- `growth-rate`: Annual growth rate multiplier
- `min-seeds`: Minimum STX required to plant
- `harvest-time`: Blocks required before uprooting
- `total-planted`: Total STX planted in this field
- `fertile`: Whether the field accepts new plantings

#### `(get-farmer-plot farmer field-id)`
Get a farmer's plot information:
- `seeds-planted`: Amount of STX staked
- `plant-time`: Block height when planted
- `last-harvest`: Last harvest block height
- `crops-grown`: Accumulated unharvested crops

#### `(calculate-ready-harvest farmer field-id)`
Calculate how much a farmer can currently harvest based on time elapsed and growth rate.

#### `(get-total-fields)`
Returns the total number of created fields.

#### `(get-farm-treasury)`
Returns the total STX held in the farm treasury.

#### `(get-fertilizer-reserve)`
Returns the available STX for farmer rewards.

### Public Functions

#### For Farmers

##### `(plant-seeds field-id seeds)`
Plant seeds in a specific field:
- **field-id**: The field to plant in
- **seeds**: Amount of STX to stake (must meet minimum)
- **Requirements**: Field must be fertile, farm must be open, sufficient STX balance
- **Effect**: Stakes STX and creates a farmer plot

##### `(harvest-crops field-id)`
Harvest grown crops from your plot:
- **field-id**: The field to harvest from
- **Requirements**: Must have a plot, sufficient fertilizer reserves
- **Effect**: Transfers harvest rewards to farmer, resets crop counter

##### `(uproot-seeds field-id)`
Withdraw your original stake:
- **field-id**: The field to uproot from
- **Requirements**: Must wait for harvest time to pass
- **Effect**: Returns original stake, removes plot, updates harvest first

#### For Farm Owner

##### `(create-field crop-name growth-rate min-seeds harvest-time)`
Create a new crop field:
- **crop-name**: Name for the crop (string, max 32 chars)
- **growth-rate**: Annual growth multiplier
- **min-seeds**: Minimum STX required to plant
- **harvest-time**: Blocks to wait before uprooting allowed

##### `(add-fertilizer amount)`
Add STX to the fertilizer reserve for farmer rewards:
- **amount**: STX to add to reward pool
- **Effect**: Increases available harvest rewards

##### `(update-field field-id growth-rate fertile)`
Modify existing field parameters:
- **field-id**: Field to update
- **growth-rate**: New growth rate
- **fertile**: Whether to allow new plantings

##### `(toggle-farm-status)`
Open or close the farm to new operations.

##### `(transfer-farm-ownership new-farmer)`
Transfer farm ownership to another principal.

##### `(emergency-harvest amount)`
Emergency withdrawal from farm treasury.

## 🎮 How to Play

### 1. Check Available Fields
```clarity
(contract-call? .cryptofarm get-field-info u1)
```

### 2. Plant Your Seeds
```clarity
(contract-call? .cryptofarm plant-seeds u1 u1000000) ;; Plant 1 STX in field 1
```

### 3. Monitor Growth
```clarity
(contract-call? .cryptofarm calculate-ready-harvest 'SP1ABC... u1)
```

### 4. Harvest Crops
```clarity
(contract-call? .cryptofarm harvest-crops u1)
```

### 5. Uproot When Ready
```clarity
(contract-call? .cryptofarm uproot-seeds u1) ;; After harvest time passes
```

## 📊 Economics

### Growth Calculation
Crops grow based on this formula:
```
harvest = (planted_amount × growth_rate × seasons_elapsed) ÷ 52560
```
Where 52560 represents blocks in a year (assuming ~10 minute blocks).

### Seasonal System
- **Season Length**: 1 block = 1 season (~10 minutes)
- **Annual Cycle**: 52,560 blocks ≈ 1 year
- **Growth**: Continuous based on elapsed time

### Sustainability
- Farm owner must maintain fertilizer reserves
- Farmers can only harvest what's available in reserves
- Original stakes are always withdrawable after harvest time

## ⚠️ Important Notes

### Security Features
- Only farm owner can create fields and manage parameters
- Farmers can only access their own plots
- Original stakes are always recoverable
- Time locks prevent immediate withdrawals

### Risk Considerations
- **Fertilizer Dependency**: Harvests require sufficient fertilizer reserves
- **Owner Controls**: Farm owner can close farm and adjust growth rates
- **Time Commitment**: Must wait for harvest time before uprooting
- **Smart Contract Risk**: Standard blockchain smart contract risks apply

### Error Codes
- `u200`: Farmer only operation
- `u201`: Not authorized
- `u202`: Insufficient seeds/balance
- `u203`: Invalid seeds amount
- `u204`: Field not found
- `u205`: Already farming this field
- `u206`: Not farming this field
- `u207`: Invalid/infertile field
- `u208`: Farm is closed
- `u209`: Invalid season
- `u210`: Crop not ready for uprooting

## 🔧 Development

### Prerequisites
- Stacks blockchain node
- Clarity CLI tools
- STX tokens for testing

### Testing
Test the contract functions in order:
1. Deploy contract
2. Create fields as owner
3. Add fertilizer reserves
4. Plant seeds as farmer
5. Wait for growth
6. Harvest crops
7. Uproot after harvest time

### Integration
This contract can be integrated with:
- Web3 farming interfaces
- NFT crop representations
- Governance tokens for farm decisions
- Multi-farm protocols