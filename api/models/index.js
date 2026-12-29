"use strict";

const fs = require("fs");
const path = require("path");
const Sequelize = require("sequelize");
const basename = path.basename(__filename);
const getConfig = require("../../config/database.js");

const db = {};

const criarModels = async () => {
  const resolvedConfig = await getConfig();
  const sequelize = new Sequelize(resolvedConfig);
  try {
    const files = await fs.promises.readdir(__dirname);

    for (const file of files) {
      if (file !== basename && file.slice(-3) === ".js") {
        const model = require(path.join(__dirname, file))(sequelize, Sequelize.DataTypes);
        db[model.name] = model;
      }
    }

    Object.keys(db).forEach(modelName => {
      if (db[modelName].associate) {
        db[modelName].associate(db);
      }
    });

    db.sequelize = sequelize;
    db.Sequelize = Sequelize;

    return db;
  } catch (error) {
    console.error("Erro ao inicializar os modelos:", error);
    throw error;
  }
};

// Uma única instância do Sequelize (e um único pool de conexões) por processo.
// Criar uma por requisição esgota as conexões do banco em rajadas de acesso.
let modelsPromise;

const initializeModels = () => {
  if (!modelsPromise) {
    modelsPromise = criarModels().catch((error) => {
      modelsPromise = undefined; // falhou: a próxima requisição tenta de novo
      throw error;
    });
  }
  return modelsPromise;
};

module.exports = initializeModels;
